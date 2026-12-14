class_name GameUi
extends CanvasLayer
## Camada de interface da partida (T-005): HUD de exploração e do turno, mira, anéis,
## mensagens, controles de PC e de toque. Só lê estado e chama APIs públicas:
## TurnController (available_actions, available_items, do_action, intent_for, hit_tier_for, sinais),
## a sala (explore_shoot, explore_shoot_dir, explore_aim, interactable_near, interact, restart,
## infected_at, is_lit, move_actor) e o Player (aim_external, aim_external_dir).
## T-026: arma em mãos (Player.equip/weapons, livre), cura fora da luta (Player.use_item, sinal
## healed), escolha curativo/kit na luta, aviso de checkpoint e tela de morte (CONTINUAR/RECOMEÇAR).
## T-059: caixa de diálogo com retrato e tela de documento (show_dialogue/show_document; ReadingView desenha).
## T-101: telas de inventário (I / botão ITENS), baú (interação "bau") e mapa (M / botão MAPA);
## pausam o jogo; estado em InventoryUi (screens), desenho e entrada na ScreensView.
## T-111: PAUSA (Esc, Start ou botão MENU): CONTINUAR, OPÇÕES, MENU INICIAL; estado em PauseMenu,
## desenho e entrada na PauseView. Tamanho do texto e idioma vêm de UiSettings.

signal dialogue_closed
signal document_closed

const PICK_MOUSE_PX := 12.0
const PICK_TOUCH_PX := 18.0
const MENU_TOUCH_GROW := 6.0  # T-114: MENU de 14 px vira ~26 px de acerto no toque
const GHOST_SPEED := 90.0  # px/s do fantasma do recuar com WASD
const START_SHOW_S := 1.8
const REINFORCE_SHOW_S := 2.5
const HINT_SHOW_S := 12.0
## Linha de teclas do turno (PC): só nos primeiros encontros; depois some para não cobrir o infectado (T-040).
const TURN_HINT_FIGHTS := 2
const TOUCH_TO_PC_S := 0.8  # evita voltar ao modo PC por mouse sintético logo após um toque
## Teclas 1–3 -> item (3: sinalizador, Ato II).
const ITEM_KEYS := {&"item_1": &"bandage", &"item_2": &"medkit", &"item_3": &"flare"}
## Combate simplificado (T-033).
const ENTRY_BANNER_S := 1.0
const EXIT_BANNER_S := 0.8
const RESULT_S := 1.5
const POPUP_S := 0.9
const PIP_FLASH_S := 0.5
## Troca de arma no PC: X ou roda do mouse (1–3 já são itens na luta).
const WEAPON_KEY := KEY_X
const HEAL_COLOR := Color(0.5, 0.92, 0.5)
## T-101: teclas das telas de inventário e mapa (PC).
const INVENTORY_KEY := KEY_I
const MAP_KEY := KEY_M
## Menu inicial (T-047): o botão MENU do canto volta para cá.
const MENU_SCENE := "res://src/ui/menu.tscn"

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
var fights_seen := 0  # encontros começados desde que a sala abriu
var safe := Vector4.ZERO
var aim_dir := Vector2.RIGHT  # mira do joystick direito (toque, exploração)
var aim_from_stick := false

var _known: Array = []  # participantes já vistos neste encontro (para avisar reforço)
var _enemy_phase := 0
var _since_touch := 99.0
var _paused_by_rotation := false
var _last_win := Vector2.ZERO
## Navegador: o 1º clique depois de a página perder o foco só dá foco, não atira. Começa desligado:
## a partida sempre vem do menu, cujo clique já deu foco à página (H3 do M3).
var focus_guard := false
var _ghost_armed := false  # WASD apertado na vez do jogador (quem vinha andando não recua sem querer)

var entry_banner_t := 0.0
var exit_banner := {}
var exit_banner_t := 0.0
var result := {}  # {text, color}
var result_t := 0.0
var popups: Array = []  # {node, pos, text, color, t}
var pip_flash := {}  # infectado -> s restantes do gomo piscando
var current_actor: Node = null  # quem age agora (actor_started)
var _hp_seen := {}  # infectado -> último hp visto
var item_choice_open := false  # escolhedor curativo/kit aberto (ação Item na luta)
var death_sel := 0  # opção escolhida no teclado na tela de morte
var menu_requested := false  # botão MENU apertado (troca de cena adiada)
var reading := ReadingState.new()  # diálogo/documento aberto (T-059)
var screens := InventoryUi.new()  # T-101: inventário, baú e mapa
var _paused_by_screen := false
var pause := PauseMenu.new()  # T-111
var _paused_by_pause := false

@onready var marks: Node2D = $Marks
@onready var hud: Control = $Hud
@onready var touch: Control = $Touch
@onready var rotate_overlay: Control = $Rotate
@onready var reading_view: Control = get_node_or_null(^"Reading")
@onready var screens_view: Control = get_node_or_null(^"Screens")
@onready var pause_view: Control = get_node_or_null(^"Pause")


func _init() -> void:
	screens.ui = self
	pause.ui = self


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 100  # depois do Player: a mira por toque prevalece
	touch_mode = DisplayServer.is_touchscreen_available()
	UiSettings.apply()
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
	turn.actor_started.connect(_on_actor_started)
	player.healed.connect(_on_healed)
	player.weapon_changed.connect(_on_weapon_changed)
	if room.has_signal(&"checkpoint_reached"):
		room.checkpoint_reached.connect(_on_checkpoint_reached)
	if room.has_signal(&"interacted"):
		room.interacted.connect(_on_interacted)


func is_bound() -> bool:
	return room != null and is_instance_valid(room)


func is_dead() -> bool:
	return is_bound() and player.hp <= 0


func in_turn() -> bool:
	return is_bound() and turn.active


func players_turn() -> bool:
	return in_turn() and turn.whose == &"player"


## Ações do turno para a interface: sem RECARREGAR fora da arma de fogo (T-028).
func actions() -> Array[StringName]:
	if not is_bound():
		return [] as Array[StringName]
	return CombatUiLogic.shown_actions(turn.available_actions(), firearm())


func valid_target() -> Node2D:
	if is_instance_valid(target) and in_turn() and turn.is_participant(target):
		return target
	return null


## Modo do combate agora (&"simple" ou &"classic"), de turn.mode.
func combat_mode() -> StringName:
	return turn.mode if is_bound() else SimpleCombat.MODE_SIMPLE


func is_simple() -> bool:
	return combat_mode() == SimpleCombat.MODE_SIMPLE


## Botão MENU no canto (T-041/T-047; toque ou clique, dentro e fora da luta): abre a PAUSA (T-111).
## Retorna se o ponto (px da tela) caiu no botão. A tela de morte segue com CONTINUAR/RECOMEÇAR.
## T-114: no toque, a área de acerto cresce mais na vertical (o botão tem 14 px de altura).
func press_menu_button(pos: Vector2, touch := false) -> bool:
	if not is_bound() or is_dead():
		return false
	var r := SimpleCombat.menu_button_rect(get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(384, 216), safe)
	r = r.grow_individual(2, MENU_TOUCH_GROW, 2, MENU_TOUCH_GROW) if touch else r.grow(2)
	if not r.has_point(pos):
		return false
	open_pause()
	return true


## PAUSA (T-111): abre por cima do jogo e pausa a árvore. Não abre lendo, com tela aberta ou morto.
func open_pause() -> bool:
	if not is_bound() or is_dead() or reading.is_reading() or screens.is_open() or pause.is_open():
		return false
	pause.open()
	item_choice_open = false
	_reset_ghost()
	if touch:
		touch.release_all()
	UiSettings.play_ui(&"ui_confirmar")
	if is_inside_tree() and not get_tree().paused:
		get_tree().paused = true
		_paused_by_pause = true
	return true


## CONTINUAR: fecha a pausa e solta a árvore (se foi ela que pausou).
func resume() -> void:
	pause.close()
	if _paused_by_pause and is_inside_tree() and not rotate_overlay.visible:
		get_tree().paused = false
	_paused_by_pause = false


## Volta ao menu inicial (T-047). Adiado como o restart (T-039): trocar a cena tira a GameUi da árvore.
## O jogo volta ao último save (a campanha só guarda ao salvar).
func go_to_menu() -> void:
	menu_requested = true
	pause.close()
	if is_inside_tree():
		get_tree().paused = false
		get_tree().change_scene_to_file.call_deferred(MENU_SCENE)


## Banner de entrada na tela: nada responde ao toque/clique.
func input_locked() -> bool:
	return in_turn() and is_simple() and entry_banner_t > 0.0


## Ordem da rodada para a fila de retratos.
func turn_order() -> Array:
	return SimpleCombat.turn_order(turn) if is_bound() else []


## Quem age agora: o jogador na vez dele; na dos infectados, o do último actor_started.
func acting_now() -> Node:
	if not in_turn():
		return null
	if turn.whose == &"player":
		return player
	if is_instance_valid(current_actor) and current_actor != player:
		return current_actor
	return null


## Motivo (id) de o botão simples estar apagado; &"" = disponível.
func simple_reason_id(button: StringName) -> StringName:
	return SimpleCombat.reason_id(turn, button, valid_target()) if is_bound() else &"wait"


## Motivo (texto) de um botão simples apagado; vazio se disponível.
func simple_reason(button: StringName) -> String:
	return SimpleCombat.reason_text(simple_reason_id(button))


## Motivo (id) de o botão do turno clássico estar indisponível; &"" = disponível (H4).
## Arma branca com o alvo fora do alcance: LONGE, mesmo sem ninguém a Perto.
func turn_reason_id(button: StringName) -> StringName:
	if not is_bound():
		return &"wait"
	if CombatUiLogic.button_action(button, actions()) != &"":
		return &""
	var action := &"push" if button == &"use" else button
	if action == &"reload" and not firearm():
		return &"no_weapon"
	var why := turn.unavailable_reason(action, valid_target())
	if why == &"nobody_near" and action == &"shoot" and valid_target() != null:
		why = &"far"
	return why if why != &"" else &"blocked"


## Motivo (texto curto) do botão clássico indisponível; vazio se disponível.
func turn_reason(button: StringName) -> String:
	return SimpleCombat.reason_text(turn_reason_id(button))


# --- Diálogo e documento (T-059) ---

## Abre a caixa de diálogo com as falas (letra a letra; clique/toque/E/Espaço avança).
func show_dialogue(lines: Array[String]) -> void:
	if reading.is_reading():
		_close_reading()
	if reading.open_dialogue(lines):
		_on_reading_opened()
	else:
		dialogue_closed.emit()


## Abre a tela do documento documentos.<id> (textos dos mapas; data, se vier, tem preferência);
## fecha com clique fora/toque/E/Esc.
func show_document(id: StringName, data := {}) -> void:
	if reading.is_reading():
		_close_reading()
	if reading.open_document(id, data):
		_on_reading_opened()
	else:
		document_closed.emit()


## Diálogo, documento ou tela (T-101) aberta: a partida deve parar o jogador e a interação.
func is_reading() -> bool:
	return reading.is_reading() or screens.is_open() or pause.is_open()


# --- Inventário, baú e mapa (T-101) ---

## Pode abrir uma tela agora: exploração, vivo, sem leitura nem outra tela, jogador livre.
func can_open_screen() -> bool:
	if not is_bound() or is_dead() or in_turn() or is_reading():
		return false
	return not bool(player.get(&"locked"))


func can_open_map() -> bool:
	return can_open_screen() and screens.has_map()


func open_inventory() -> bool:
	return _open_screen(InventoryUi.Screen.INVENTORY, can_open_screen())


## Baú (interação "bau"): só na CAMPANHA (precisa do conteúdo do baú nas Interactions).
func open_chest() -> bool:
	return _open_screen(InventoryUi.Screen.CHEST, can_open_screen() and screens.interactions() != null)


func open_map() -> bool:
	return _open_screen(InventoryUi.Screen.MAP, can_open_map())


## Troca a tela aberta (inventário <-> mapa) sem despausar.
func switch_screen(s: InventoryUi.Screen) -> bool:
	if not screens.is_open() or reading.is_reading():
		return false
	if s == InventoryUi.Screen.MAP and not screens.has_map():
		return false
	screens.open(s)
	return true


func _open_screen(s: InventoryUi.Screen, ok: bool) -> bool:
	if not ok:
		return false
	screens.open(s)
	item_choice_open = false
	_reset_ghost()
	if touch:
		touch.release_all()
	if is_inside_tree() and not get_tree().paused:
		get_tree().paused = true
		_paused_by_screen = true
	return true


func close_screen() -> void:
	if reading.is_reading():
		_close_reading()
	screens.close()
	if _paused_by_screen and is_inside_tree() and not rotate_overlay.visible:
		get_tree().paused = false
	_paused_by_screen = false


func _on_interacted(_obj: Node, result: Dictionary) -> void:
	if result.get("event", &"") == Interactions.EVENT_CHEST:
		open_chest()


## I/M na exploração (PC).
func _screen_key(event: InputEvent) -> bool:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return false
	if event.physical_keycode == INVENTORY_KEY:
		return open_inventory()
	if event.physical_keycode == MAP_KEY:
		return open_map()
	return false


## Mais um arquivo de textos (documentos.<id>) para show_document achar pelo id.
func add_text_source(path: String) -> void:
	ReadingState.add_source(path)


## Contador "DOCUMENTOS n/total" da tela de documento; o total cobre a campanha inteira
## (prólogo + floresta), mesmo que a partida só conheça os do mapa atual.
func set_documents_read(n: int, total: int) -> void:
	reading.docs_read = n
	reading.docs_total = maxi(total, ReadingState.docs_known())


## Clique/toque/E/Espaço no diálogo: completa a fala ou passa à próxima (fecha na última).
func advance_dialogue() -> void:
	if reading.mode == ReadingState.Mode.DIALOGUE and reading.advance():
		dialogue_closed.emit()


func close_document() -> void:
	if reading.mode == ReadingState.Mode.DOCUMENT:
		reading.close()
		document_closed.emit()


func _close_reading() -> void:
	if reading.mode == ReadingState.Mode.DIALOGUE:
		reading.close()
		dialogue_closed.emit()
	else:
		close_document()


func _on_reading_opened() -> void:
	item_choice_open = false
	_reset_ghost()
	if touch:
		touch.release_all()


# --- Arma, cura e morte (T-026) ---

## Arma em mãos é branca (faca, pé de cabra)?
func melee() -> bool:
	return is_bound() and LoadoutUi.is_melee(turn)


## Arma de fogo em mãos (a pistola)? Sem arma ou com arma branca, não há o que recarregar (T-028).
func firearm() -> bool:
	return is_bound() and turn.has_weapon() and not LoadoutUi.is_melee(turn)


## Tem para onde trocar de arma agora?
func can_swap_weapon() -> bool:
	return is_bound() and player.hp > 0 and LoadoutUi.next_weapon(player.weapons, player.equipped) != &""


## Passa para a próxima arma (livre: não gasta a vez, vale na luta e fora). Retorna se trocou.
func cycle_weapon() -> bool:
	if not can_swap_weapon() or input_locked():
		return false
	return player.equip(LoadoutUi.next_weapon(player.weapons, player.equipped))


## Pode curar fora da luta agora (botão CURA aceso)?
func can_heal_explore() -> bool:
	return is_bound() and not in_turn() and not player.usable_heals().is_empty()


## Cura fora da luta (botão CURA; Q no PC fica com o Player). Retorna quanto subiu.
func heal_explore(item: StringName = &"") -> int:
	if not is_bound() or in_turn():
		return 0
	return player.use_item(item)


## Itens de cura usáveis agora na luta (curativo antes do kit).
func turn_items() -> Array[StringName]:
	return turn.available_items() if is_bound() else ([] as Array[StringName])


## Escolhe o item do escolhedor e faz a ação Item.
func pick_item(item: StringName) -> void:
	item_choice_open = false
	act(&"item", Vector2.ZERO, item)


func close_item_choice() -> void:
	item_choice_open = false


## Opções da tela de morte (CONTINUAR só com checkpoint).
func death_options() -> Array[StringName]:
	var cp: bool = is_bound() and room.has_method(&"has_checkpoint") and room.has_checkpoint()
	return LoadoutUi.death_options(cp)


## Escolha na tela de morte: continuar do checkpoint ou recomeçar a sala.
func choose_death(option: StringName) -> void:
	if not is_dead():
		return
	if option == &"continue" and room.has_method(&"continue_from_checkpoint") and room.continue_from_checkpoint():
		_after_continue()
		return
	restart()


func move_death_selection(step: int) -> void:
	death_sel = LoadoutUi.move_selection(death_sel, step, death_options().size())


func _after_continue() -> void:
	death_sel = 0
	item_choice_open = false
	target = null
	current_actor = null
	messages.clear()
	popups.clear()
	result_t = 0.0
	exit_banner_t = 0.0
	entry_banner_t = 0.0
	_reset_ghost()
	if touch:
		touch.release_all()


func _on_healed(_item: StringName, amount: int) -> void:
	if amount <= 0:
		return
	add_popup(player, LoadoutUi.heal_popup(amount), HEAL_COLOR, true)
	messages.push(LoadoutUi.heal_popup(amount), HEAL_COLOR)


func _on_weapon_changed(id: StringName) -> void:
	messages.push(UiText.t("msg.weapon", {w = LoadoutUi.weapon_name(id)}))


func _on_checkpoint_reached(_id: StringName) -> void:
	messages.push(UiText.t("hud.checkpoint"), HEAL_COLOR)


func retreat_px() -> float:
	return float(turn.data.get("player", {}).get("retreat_px", 48)) if is_bound() else 48.0


# --- Sinais da partida ---

func _on_encounter_started(kind: StringName) -> void:
	start_kind = kind
	start_t = START_SHOW_S
	fights_seen += 1
	entry_banner_t = ENTRY_BANNER_S
	exit_banner_t = 0.0
	result_t = 0.0
	popups.clear()
	pip_flash.clear()
	_hp_seen.clear()
	for e in turn.participants:
		_hp_seen[e] = e.hp
	current_actor = null
	messages.clear()
	_known = turn.participants.duplicate()
	target = _nearest_participant()
	_reset_ghost()


func _on_turn_changed(whose: StringName) -> void:
	_reset_ghost()
	item_choice_open = false
	if whose == &"enemies":
		_enemy_phase += 1
	if not turn.active:
		return
	_check_reinforcements()
	if valid_target() == null:
		target = _nearest_participant()


func _on_actor_started(actor: Node) -> void:
	current_actor = actor


func _on_action_resolved(info: Dictionary) -> void:
	_simple_feedback(info)
	if is_simple():
		return  # no simples, a linha de resultado e os números substituem a mensagem de cima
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


func _on_encounter_ended(end_result: StringName) -> void:
	start_kind = &""
	start_t = 0.0
	entry_banner_t = 0.0
	item_choice_open = false
	target = null
	current_actor = null
	_known.clear()
	_reset_ghost()
	if is_simple():
		exit_banner = SimpleCombat.exit_banner(end_result)
		exit_banner_t = EXIT_BANNER_S if not exit_banner.is_empty() else 0.0
		return
	var col := CombatUiLogic.BAD_COLOR if end_result == &"dead" else CombatUiLogic.MSG_COLOR
	messages.push(CombatUiLogic.end_text(end_result), col)


## Números subindo, gomo que pisca e linha de resultado (simples).
func _simple_feedback(info: Dictionary) -> void:
	var e: Node2D = null
	if info.get("actor") is StringName:
		e = info.get("target") as Node2D if is_instance_valid(info.get("target")) else null
	var pop := SimpleCombat.popup_for(info)
	if info.get("actor") is StringName and info.get("action") == &"item" and info.get("ok", false) and int(info.get("heal", 0)) > 0:
		pop = {text = LoadoutUi.heal_popup(int(info.heal)), color = HEAL_COLOR, on_player = true}
	if not pop.is_empty():
		var who: Node2D = player if pop.on_player else e
		if who != null:
			add_popup(who, pop.text, pop.color, pop.color == HEAL_COLOR)
	var remaining := -1
	if e != null and "hp" in e:
		remaining = SimpleCombat.hp_pips(e.hp, e.max_hp).x
		if int(_hp_seen.get(e, e.max_hp)) > e.hp:
			pip_flash[e] = PIP_FLASH_S
		_hp_seen[e] = e.hp
	var line := SimpleCombat.result_line(info, remaining)
	if line.text != "":
		result = line
		result_t = RESULT_S


## Número que sobe sobre node (H6): cada um ganha uma vaga livre (empilha para cima) e a cura
## sobe à esquerda, o dano à direita; assim +15 e -15 seguidos não caem no mesmo ponto.
func add_popup(node: Node2D, text: String, color: Color, heal := false) -> void:
	var used := []
	for p in popups:
		if p.node == node:
			used.append(int(p.get("slot", 0)))
	var slot := 0
	while used.has(slot):
		slot += 1
	popups.append({node = node, pos = node.global_position, text = text, color = color, t = POPUP_S, slot = slot, side = -1 if heal else 1})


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
	var action := SimpleCombat.button_action(button, avail, player.mag, not firearm()) if button == &"attack" \
		else CombatUiLogic.button_action(button, avail)
	if action == &"item" and item != &"" and not turn.available_items().has(item):
		action = &""
	if action == &"item" and item == &"" and LoadoutUi.needs_item_choice(turn_items()) \
			and not (is_simple() and simple_reason_id(&"item") != &""):
		item_choice_open = not item_choice_open  # curativo ou kit: o jogador escolhe
		return
	item_choice_open = false
	if is_simple() and SimpleCombat.BUTTONS.has(button) and simple_reason_id(button) != &"":
		action = &""  # apagado (ex.: alvo longe)
	if action == &"":
		var label := CombatUiLogic.button_label(button, melee())
		if is_simple():
			var why := simple_reason(button)
			result = {text = "%s: %s" % [SimpleCombat.button_label(button, player.mag, not firearm()), why] if why != "" else UiText.t("turn.unavailable", {a = label}), color = CombatUiLogic.BAD_COLOR}
			result_t = RESULT_S
		else:
			messages.push(UiText.t("turn.unavailable_why", {a = label, r = turn_reason(button)}), CombatUiLogic.BAD_COLOR)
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


## Adiado (T-039): recarregar a cena tira a GameUi da árvore; quem chamou ainda marca o evento.
func restart() -> void:
	if is_bound() and room.has_method(&"restart"):
		room.call_deferred(&"restart")


## Mostrar a linha de teclas do turno (PC)?
func show_turn_hints() -> bool:
	return fights_seen <= TURN_HINT_FIGHTS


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


## Entrada (teclas/joystick, na tela) → direção no mundo pela sala (no iso, projetada; T-048).
func input_to_world(v: Vector2) -> Vector2:
	return room.input_to_world(v) if is_bound() and room.has_method(&"input_to_world") else v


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


## Intenção no simples: {text, color}; "?" no escuro ou em quem não mostra intenção; vazio = nada.
func intent_word_of(e: Node2D) -> Dictionary:
	if not in_turn():
		return {}
	var lit: bool = bool(e.stats.get("shows_intent", true)) and room.is_lit(e.global_position)
	if not lit:
		return SimpleCombat.intent_word(&"", false)
	var a: StringName = turn.intent_for(e).get("action", &"")
	return {} if a == &"" else SimpleCombat.intent_word(a, true)


# --- Quadro a quadro ---

func _process(delta: float) -> void:
	if Vector2(get_tree().root.size) != _last_win:
		_on_resize()  # no navegador o sinal de tamanho nem sempre chega aqui
	_since_touch += delta
	messages.tick(delta)
	reading.tick(delta)
	screens.tick(delta)
	start_t = maxf(0.0, start_t - delta)
	tick_simple(delta)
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
	if reading_view:
		reading_view.queue_redraw()
	if screens_view:
		screens_view.queue_redraw()
	if pause_view:
		pause_view.queue_redraw()


## Tempos do simples: banners, linha de resultado, números e gomo piscando.
func tick_simple(delta: float) -> void:
	entry_banner_t = maxf(0.0, entry_banner_t - delta)
	exit_banner_t = maxf(0.0, exit_banner_t - delta)
	result_t = maxf(0.0, result_t - delta)
	for p in popups:
		p.t -= delta
	popups = popups.filter(func(p): return p.t > 0.0)
	for k in pip_flash.keys():
		pip_flash[k] -= delta
		if pip_flash[k] <= 0.0:
			pip_flash.erase(k)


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
	if touch_mode or not players_turn() or not actions().has(&"retreat") or is_simple():
		if not touch_mode:
			_reset_ghost()
		return
	var v := input_to_world(Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down"))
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
	if not is_bound() or rotate_overlay.visible or is_reading():
		return  # lendo: a ReadingView trata a entrada
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return  # clique sintético de um toque: o toque é tratado em Touch
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		return
	if _menu_click(event):
		get_viewport().set_input_as_handled()
		return
	if consume_focus_click(event):
		get_viewport().set_input_as_handled()
		return
	if player.hp <= 0:
		_death_input(event)
		return
	if _pause_key(event):
		get_viewport().set_input_as_handled()
		return
	if _is_weapon_key(event):
		get_viewport().set_input_as_handled()
		cycle_weapon()
		return
	if not turn.active:
		_explore_input(event)
	else:
		_turn_input(event)


## Clique esquerdo no botão MENU: vale já no 1º clique, mesmo com a guarda de foco (H3).
func _menu_click(event: InputEvent) -> bool:
	if not (event is InputEventMouseButton) or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return false
	if press_menu_button(event.position):
		focus_guard = false
		return true
	return false


## Tela de morte no PC: A/D (ou setas) escolhe, Enter confirma; clique num botão escolhe direto.
func _death_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var opts := death_options()
	death_sel = clampi(death_sel, 0, opts.size() - 1)
	if event.is_action_pressed(&"move_left") or event.is_action_pressed(&"move_up"):
		move_death_selection(-1)
	elif event.is_action_pressed(&"move_right") or event.is_action_pressed(&"move_down"):
		move_death_selection(1)
	elif event.is_action_pressed(&"restart") or event.is_action_pressed(&"confirm") or event.is_action_pressed(&"interact"):
		choose_death(opts[death_sel])
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var rects := LoadoutUi.death_rects(get_viewport().get_visible_rect().size, opts)
		for o in rects:
			if (rects[o] as Rect2).grow(2).has_point(event.position):
				choose_death(o)
				break
	else:
		return
	get_viewport().set_input_as_handled()


## Esc ou Start abrem a PAUSA (T-111). Na luta, Esc ainda cancela antes o recuo e o escolhedor de item.
func _pause_key(event: InputEvent) -> bool:
	if not PauseMenu.is_pause_key(event) or event.is_echo():
		return false
	if in_turn() and (ghost_active or item_choice_open) and not (event is InputEventJoypadButton):
		return false
	return open_pause()


## X ou roda do mouse: troca de arma (livre).
func _is_weapon_key(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo and event.physical_keycode == WEAPON_KEY
	if event is InputEventMouseButton:
		return event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
	return false


func _explore_input(event: InputEvent) -> void:
	if _screen_key(event):
		get_viewport().set_input_as_handled()
		return
	var mouse: Vector2 = room.get_global_mouse_position()
	if event.is_action_pressed(&"shoot") and event is InputEventMouseButton and press_menu_button(event.position):
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"shoot"):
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
	elif r == &"reload":
		messages.push(UiText.t("msg.auto_reload"))
	elif r == &"shot":
		messages.push(UiText.t("msg.explore_shot"))


func _turn_input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		return
	if not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"shoot") and event is InputEventMouseButton and press_menu_button(event.position):
		return
	if input_locked():
		return
	if event.is_action_pressed(&"target_next"):
		cycle_target()
		return
	if not players_turn():
		return
	if item_choice_open and _item_choice_input(event):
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
			act(&"attack" if is_simple() else &"shoot")
	elif event.is_action_pressed(&"aim"):
		act(&"aim")
	elif event.is_action_pressed(&"confirm"):
		if ghost_active:
			confirm_retreat(ghost_offset)
	elif event.is_action_pressed(&"ui_cancel"):
		_reset_ghost()
	elif event.is_action_pressed(&"interact"):
		act(&"push" if is_simple() else &"use")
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


## Escolhedor de item aberto: 1/2 (ou Q = padrão) escolhe, Esc volta, clique num botão escolhe.
func _item_choice_input(event: InputEvent) -> bool:
	var k := _item_key(event)
	if k != &"":
		pick_item(k)
	elif event.is_action_pressed(&"heal"):
		pick_item(turn_items()[0] if not turn_items().is_empty() else &"")
	elif event.is_action_pressed(&"ui_cancel"):
		close_item_choice()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var rects := item_choice_rects()
		for it in rects:
			if (rects[it] as Rect2).grow(2).has_point(event.position):
				pick_item(it)
				return true
		close_item_choice()
		return false
	else:
		return false
	return true


## Botões do escolhedor de item, acima do botão Item do modo atual.
func item_choice_rects() -> Dictionary:
	if not item_choice_open or not is_bound():
		return {}
	var size_v := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(384, 216)
	var anchor: Rect2 = SimpleCombat.button_rects(size_v, safe)[&"item"] if is_simple() \
		else CombatUiLogic.button_rects(size_v, safe, false)[&"item"]
	return LoadoutUi.item_choice_rects(anchor, turn_items(), size_v.x)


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
		get_tree().paused = _paused_by_screen or _paused_by_pause  # T-101/T-111: tela ou pausa seguem pausadas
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
