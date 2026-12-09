class_name GameUi
extends CanvasLayer
## Camada de interface da partida (T-005): HUD de exploração e do turno, mira, anéis,
## mensagens, controles de PC e de toque. Só lê estado e chama APIs públicas:
## TurnController (available_actions, available_items, do_action, intent_for, hit_tier_for, sinais),
## a sala (explore_shoot, explore_shoot_dir, explore_aim, interactable_near, interact, restart,
## infected_at, is_lit, move_actor) e o Player (aim_external, aim_external_dir).

const PICK_MOUSE_PX := 12.0
const PICK_TOUCH_PX := 18.0
const GHOST_SPEED := 90.0  # px/s do fantasma do recuar com WASD
const START_SHOW_S := 1.8
const REINFORCE_SHOW_S := 2.5
const HINT_SHOW_S := 12.0
const TOUCH_TO_PC_S := 0.8  # evita voltar ao modo PC por mouse sintético logo após um toque
## Teclas 1–3 -> item (3: sinalizador, Ato II).
const ITEM_KEYS := {&"item_1": &"bandage", &"item_2": &"medkit", &"item_3": &"flare"}

@export var room_path: NodePath

var room: Object
var turn: TurnController
var player: Player

var touch_mode := false
var target: Node2D = null
var hover: Node2D = null
var ghost_active := false
var ghost_offset := Vector2.ZERO
var messages := MessageQueue.new()
var start_kind: StringName = &""
var start_t := 0.0
var reinforce_t := 0.0
var hint_t := HINT_SHOW_S
var safe := Vector4.ZERO
var aim_dir := Vector2.RIGHT  # mira do joystick direito (toque, exploração)
var aim_from_stick := false

var _known: Array = []  # participantes já vistos neste encontro (para avisar reforço)
var _enemy_phase := 0
var _since_touch := 99.0
var _paused_by_rotation := false
var _last_win := Vector2.ZERO
var focus_guard := OS.has_feature("web")  # navegador: o 1º clique só dá foco à página, não atira
var _ghost_armed := false  # WASD apertado na vez do jogador (quem vinha andando não recua sem querer)

@onready var marks: Node2D = $Marks
@onready var hud: Control = $Hud
@onready var touch: Control = $Touch
@onready var rotate_overlay: Control = $Rotate


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 100  # depois do Player: a mira por toque prevalece
	touch_mode = DisplayServer.is_touchscreen_available()
	UiText.load_locale()
	if not room_path.is_empty():
		bind(get_node_or_null(room_path))
	get_tree().root.size_changed.connect(_on_resize)
	_on_resize()


## Liga a interface à sala (mundo + TurnController + jogador).
func bind(p_room: Object) -> void:
	if p_room == null or not ("turn" in p_room) or not ("player" in p_room):
		return
	room = p_room
	turn = room.turn
	player = room.player
	aim_dir = Vector2.from_angle(player.aim_angle)
	turn.encounter_started.connect(_on_encounter_started)
	turn.turn_changed.connect(_on_turn_changed)
	turn.action_resolved.connect(_on_action_resolved)
	turn.encounter_ended.connect(_on_encounter_ended)


func is_bound() -> bool:
	return room != null and is_instance_valid(room)


func is_dead() -> bool:
	return is_bound() and player.hp <= 0


func in_turn() -> bool:
	return is_bound() and turn.active


func players_turn() -> bool:
	return in_turn() and turn.whose == &"player"


func actions() -> Array[StringName]:
	return turn.available_actions() if is_bound() else ([] as Array[StringName])


func valid_target() -> Node2D:
	if is_instance_valid(target) and in_turn() and turn.is_participant(target):
		return target
	return null


func retreat_px() -> float:
	return float(turn.data.get("player", {}).get("retreat_px", 48)) if is_bound() else 48.0


# --- Sinais da partida ---

func _on_encounter_started(kind: StringName) -> void:
	start_kind = kind
	start_t = START_SHOW_S
	messages.clear()
	_known = turn.participants.duplicate()
	target = _nearest_participant()
	_reset_ghost()


func _on_turn_changed(whose: StringName) -> void:
	_reset_ghost()
	if whose == &"enemies":
		_enemy_phase += 1
	if not turn.active:
		return
	_check_reinforcements()
	if valid_target() == null:
		target = _nearest_participant()


func _on_action_resolved(info: Dictionary) -> void:
	if info.get("actor") is StringName:
		var m := CombatUiLogic.player_message(info)
		messages.push(m.text, m.color)
		if info.get("downed", false):
			target = null
	else:
		var e: Node = info.get("actor")
		var kind: StringName = e.kind if is_instance_valid(e) and "kind" in e else &"common"
		var dmg := int(info.get("damage", 0))
		var col := CombatUiLogic.BAD_COLOR if dmg > 0 else CombatUiLogic.MSG_COLOR
		messages.push(CombatUiLogic.enemy_message(kind, info.get("action", &"idle"), dmg), col, "e%d" % _enemy_phase)


func _on_encounter_ended(result: StringName) -> void:
	start_kind = &""
	start_t = 0.0
	target = null
	_known.clear()
	_reset_ghost()
	var col := CombatUiLogic.BAD_COLOR if result == &"dead" else CombatUiLogic.MSG_COLOR
	messages.push(CombatUiLogic.end_text(result), col)


func _check_reinforcements() -> void:
	var fresh := false
	for e in turn.participants:
		if not _known.has(e):
			_known.append(e)
			fresh = true
	if fresh:
		reinforce_t = REINFORCE_SHOW_S
		messages.push(UiText.t("turn.reinforcement"), CombatUiLogic.BAD_COLOR)


# --- Ações (PC e toque chamam daqui) ---

## Faz a ação do turno (button pode ser &"use"). point: destino do recuar; item: id do item (vazio = padrão).
func act(button: StringName, point := Vector2.ZERO, item: StringName = &"") -> void:
	if not players_turn():
		return
	var avail := actions()
	var action := CombatUiLogic.button_action(button, avail)
	if action == &"item" and item != &"" and not turn.available_items().has(item):
		action = &""
	if action == &"":
		var label := CombatUiLogic.button_label(button)
		messages.push(UiText.t("turn.unavailable", {a = label}), CombatUiLogic.BAD_COLOR)
		return
	var t: Node = valid_target()
	match action:
		&"talk":
			t = null  # o TurnController acha o estágio 1
		&"flashlight":
			if player.flashlight_on:
				t = null  # apaga; acesa a partir do alvo
		&"retreat":
			t = null
	turn.do_action(action, t, point, item)
	_reset_ghost()


func select(t: Node2D) -> void:
	if t != null and in_turn() and turn.is_participant(t):
		target = t


func cycle_target() -> void:
	if not in_turn() or turn.participants.is_empty():
		return
	var list := turn.participants.duplicate()
	list.sort_custom(func(a, b): return _dist(a) < _dist(b))
	var i := list.find(valid_target())
	target = list[(i + 1) % list.size()]


func confirm_retreat(offset: Vector2) -> void:
	if offset.length() < 2.0:
		_reset_ghost()
		return
	act(&"retreat", player.global_position + offset.limit_length(retreat_px()))


func restart() -> void:
	if is_bound() and room.has_method(&"restart"):
		room.restart()


## Há algo para interagir por perto (acende o USAR na exploração).
func can_interact() -> bool:
	return is_bound() and not in_turn() and room.has_method(&"interactable_near") and room.interactable_near() != null


## USAR/E na exploração.
func interact_explore() -> bool:
	return can_interact() and room.interact()


## Tiro na exploração pelo joystick direito (direção do joystick).
func shoot_explore_dir(dir: Vector2) -> void:
	if is_bound() and not in_turn() and player.hp > 0:
		_explore_shot_message(room.explore_shoot_dir(dir))


## Toque num infectado na exploração: mira nele (abre o encontro; surpresa se não alerta).
func tap_explore(screen_pos: Vector2) -> bool:
	if not is_bound() or in_turn() or player.hp <= 0:
		return false
	var p := screen_to_world(screen_pos)
	var e: Node2D = room.infected_at(p, PICK_TOUCH_PX)
	if e == null or not room.explore_aim(p, PICK_TOUCH_PX):
		return false
	select(e)
	return true


## Toque/LUZ na exploração.
func toggle_flashlight_explore() -> void:
	if is_bound() and not in_turn() and player.hp > 0:
		player.toggle_flashlight()


func world_to_screen(p: Vector2) -> Vector2:
	return room.get_viewport().get_canvas_transform() * p


func screen_to_world(p: Vector2) -> Vector2:
	return room.get_viewport().get_canvas_transform().affine_inverse() * p


## Ícone de intenção do infectado (vazio = não mostrar). Só iluminado e na vez do jogador.
func intent_of(e: Node2D) -> StringName:
	if not players_turn() or not bool(e.stats.get("shows_intent", true)):
		return &""
	if not room.is_lit(e.global_position):
		return &""
	return turn.intent_for(e).get("action", &"")


# --- Quadro a quadro ---

func _process(delta: float) -> void:
	if Vector2(get_tree().root.size) != _last_win:
		_on_resize()  # no navegador o sinal de tamanho nem sempre chega aqui
	_since_touch += delta
	messages.tick(delta)
	start_t = maxf(0.0, start_t - delta)
	reinforce_t = maxf(0.0, reinforce_t - delta)
	hint_t = maxf(0.0, hint_t - delta)
	if is_bound():
		if in_turn() and valid_target() == null:
			target = _nearest_participant()
		_update_pc_ghost(delta)
		hover = null
		if not touch_mode and in_turn():
			var h: Node2D = room.infected_at(room.get_global_mouse_position(), PICK_MOUSE_PX)
			if h and turn.is_participant(h):
				hover = h
	marks.queue_redraw()
	hud.queue_redraw()
	touch.queue_redraw()
	rotate_overlay.queue_redraw()


func _physics_process(_delta: float) -> void:
	# No toque não há mouse: a mira vai para o alvo (turno) ou segue o joystick direito.
	if not is_bound():
		return
	if not touch_mode:
		if player.external_aim:
			player.release_external_aim()
		return
	if player.hp <= 0:
		return
	var t := valid_target()
	if t:
		player.aim_external(t.global_position)
	else:
		player.aim_external_dir(aim_dir)


func _update_pc_ghost(delta: float) -> void:
	if touch_mode or not players_turn() or not actions().has(&"retreat"):
		if not touch_mode:
			_reset_ghost()
		return
	var v := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if _ghost_armed and v != Vector2.ZERO:
		ghost_active = true
		ghost_offset = (ghost_offset + v * GHOST_SPEED * delta).limit_length(retreat_px())


func _reset_ghost() -> void:
	_ghost_armed = false
	ghost_active = false
	ghost_offset = Vector2.ZERO


# --- Entrada ---

## Troca entre modo toque e PC conforme a última entrada (chamado por Touch._input).
func note_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_since_touch = 0.0
		if not touch_mode:
			touch_mode = true
			_reset_ghost()
	elif touch_mode and _since_touch > TOUCH_TO_PC_S:
		if event is InputEventKey or (event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION):
			touch_mode = false
			touch.release_all()


## Página sem foco (navegador): engole o 1º clique, que só serve para dar foco.
## Tecla ou botão de controle antes disso mostra que a página já tem foco.
func consume_focus_click(event: InputEvent) -> bool:
	if not focus_guard or not event.is_pressed():
		return false
	if event is InputEventKey or event is InputEventJoypadButton:
		focus_guard = false
		return false
	if event is InputEventMouseButton:
		focus_guard = false
		return true
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and OS.has_feature("web"):
		focus_guard = true


func _unhandled_input(event: InputEvent) -> void:
	if not is_bound() or rotate_overlay.visible:
		return
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return  # clique sintético de um toque: o toque é tratado em Touch
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		return
	if consume_focus_click(event):
		get_viewport().set_input_as_handled()
		return
	if player.hp <= 0:
		if event.is_action_pressed(&"restart"):
			restart()
			get_viewport().set_input_as_handled()
		return
	if not turn.active:
		_explore_input(event)
	else:
		_turn_input(event)


func _explore_input(event: InputEvent) -> void:
	var mouse: Vector2 = room.get_global_mouse_position()
	if event.is_action_pressed(&"shoot"):
		_explore_shot_message(room.explore_shoot(mouse))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"aim"):
		var e: Node2D = room.infected_at(mouse, PICK_MOUSE_PX)
		if room.explore_aim(mouse):
			select(e)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"interact"):
		if interact_explore():
			get_viewport().set_input_as_handled()


func _explore_shot_message(r: StringName) -> void:
	if r == &"dry":
		messages.push(UiText.t("msg.dry"), CombatUiLogic.BAD_COLOR)
	elif r == &"shot":
		messages.push(UiText.t("msg.explore_shot"))


func _turn_input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		return
	if not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"target_next"):
		cycle_target()
		return
	if not players_turn():
		return
	for a in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		if event.is_action_pressed(a):
			_ghost_armed = actions().has(&"retreat")
			return
	if event.is_action_pressed(&"shoot"):
		if ghost_active:
			confirm_retreat(ghost_offset)
			return
		var t: Node2D = room.infected_at(room.get_global_mouse_position(), PICK_MOUSE_PX)
		if t and turn.is_participant(t) and t != valid_target():
			target = t  # 1º clique escolhe; clique no alvo (ou no vazio) atira
		else:
			act(&"shoot")
	elif event.is_action_pressed(&"aim"):
		act(&"aim")
	elif event.is_action_pressed(&"confirm"):
		if ghost_active:
			confirm_retreat(ghost_offset)
	elif event.is_action_pressed(&"ui_cancel"):
		_reset_ghost()
	elif event.is_action_pressed(&"interact"):
		act(&"use")
	elif event.is_action_pressed(&"reload"):
		act(&"reload")
	elif event.is_action_pressed(&"heal"):
		act(&"item")
	elif _item_key(event) != &"":
		act(&"item", Vector2.ZERO, _item_key(event))
	elif event.is_action_pressed(&"flashlight"):
		act(&"flashlight")
	elif event.is_action_pressed(&"quiet"):
		act(&"quiet")
	elif event.is_action_pressed(&"run"):
		act(&"flee")


func _item_key(event: InputEvent) -> StringName:
	for k in ITEM_KEYS:
		if event.is_action_pressed(k):
			return ITEM_KEYS[k]
	return &""


# --- Tela ---

func _on_resize() -> void:
	var win := Vector2(get_tree().root.size)
	_last_win = win
	var vp := get_viewport().get_visible_rect().size
	var sr := Rect2(DisplayServer.get_display_safe_area())
	var inside := sr.position.x >= 0 and sr.position.y >= 0 and sr.end.x <= win.x + 1 and sr.end.y <= win.y + 1
	safe = CombatUiLogic.safe_margins(win, sr, vp) if inside else Vector4.ZERO
	var portrait := CombatUiLogic.needs_rotation(win)
	rotate_overlay.visible = portrait
	if portrait and not get_tree().paused:
		get_tree().paused = true
		_paused_by_rotation = true
	elif not portrait and _paused_by_rotation:
		get_tree().paused = false
		_paused_by_rotation = false
	if portrait:
		touch.release_all()


func _nearest_participant() -> Node2D:
	var best: Node2D = null
	if not in_turn():
		return null
	for e in turn.participants:
		if is_instance_valid(e) and (best == null or _dist(e) < _dist(best)):
			best = e
	return best


func _dist(e: Node2D) -> float:
	return player.global_position.distance_to(e.global_position)
