extends Node2D
## Sala de teste do M1 (decisão 7): exploração com luz e som e entrada no modo turno.
## É também o "mundo" do TurnController (has_los, is_lit, emit_noise, move_actor...).

const WALL_MASK := 1
const INTERACT_PX := 24.0  # USAR acende com algo do grupo "interactable" até aqui
const AIM_ASSIST_DEG := 15.0  # ajuda de mira do joystick direito (GDD 3)
const BODY_OFFSET := Vector2(0, -20)  # meio do corpo do sprite 32×48 em relação ao pé
const NAV_MARGIN_PX := 1.0  # folga extra da navegação além do raio do infectado

@export var night := true
@export var world_rect := Rect2(0, 0, 960, 480)
## HUD e marcas de depuração da T-004 (Shift+F3 liga/desliga). A interface é a GameUi (src/ui/).
@export var debug_overlay := false

## Modo de combate trocou (F3 ou set_combat_mode): &"simple" ou &"classic".
signal combat_mode_changed(mode: StringName)
## Checkpoint automático salvo (a interface mostra o aviso).
signal checkpoint_reached(id: StringName)

@onready var player: Player = $Actors/Player
@onready var turn: TurnController = $TurnController
@onready var hud = $DebugHud
@onready var overlay = $TurnOverlay

var data: Dictionary = {}
var _grace := 0.0  # depois de fugir: sem novo gatilho
var _no_ambush := 0.0  # depois de fugir: encontro reabre como contato, sem emboscada
## Último checkpoint (SaveState.capture), só em memória; vazio se nenhum.
var checkpoint: Dictionary = {}
## Grade de navegação dos infectados (T-025); nula fora da cena (testes com mundo dublê).
var nav: NavGrid = null
var _cam_tween: Tween


func _ready() -> void:
	data = CombatData.load_default()
	Perception.configure(data.get("encounter", {}))
	build_nav()
	$CanvasModulate.color = LightConfig.ambient(LightConfig.get_default(), night)
	player.room = self
	player.setup(data)
	for lamp in get_tree().get_nodes_in_group(&"scene_lights"):
		lamp.room = self
	var enemies: Dictionary = data.get("enemies", {})
	for e in infected_list():
		e.room = self
		e.setup(enemies.get(String(e.kind), {}))
		e.spacing_px = float(data.get("encounter", {}).get("spacing_px", e.spacing_px))
	var cam: Camera2D = $Actors/Player/Camera2D
	CameraConfig.apply(cam)
	cam.limit_left = int(world_rect.position.x)
	cam.limit_top = int(world_rect.position.y)
	cam.limit_right = int(world_rect.end.x)
	cam.limit_bottom = int(world_rect.end.y)
	turn.setup(self, player, data)
	turn.encounter_ended.connect(_on_encounter_ended)
	turn.encounter_started.connect(func(_k): frame_encounter())
	turn.turn_changed.connect(func(w): if w == &"player": frame_encounter())
	hud.setup(self)
	overlay.setup(self)
	hud.set_process_unhandled_input(false)  # teclas de depuração 0–9/Tab/clique desligadas
	set_debug(debug_overlay)


func set_debug(on: bool) -> void:
	debug_overlay = on
	hud.visible = on
	hud.set_process(on)
	overlay.visible = on


func _physics_process(delta: float) -> void:
	_grace = maxf(0.0, _grace - delta)
	_no_ambush = maxf(0.0, _no_ambush - delta)
	if turn.active or player.hp <= 0:
		return
	check_checkpoints()
	if _grace > 0.0:
		return
	# Gatilho: infectado perseguindo, com linha de visão, a até trigger_px (180).
	for e in infected_list():
		var d := player.global_position.distance_to(e.global_position)
		if e.is_chasing() and d <= Perception.trigger_px and Perception.triggers_turn(true, d, has_los(e.global_position, player.global_position)):
			begin_encounter(e)
			return


## F3 alterna o modo de combate (fora da luta); Shift+F3 liga/desliga a depuração.
func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_toggle"):
		if (event as InputEventKey).shift_pressed:
			set_debug(not debug_overlay)
		else:
			toggle_combat_mode()
		get_viewport().set_input_as_handled()


## Troca o modo de combate (&"simple" / &"classic"). Só fora da luta; retorna se trocou.
func set_combat_mode(mode: StringName) -> bool:
	if turn.mode == mode:
		return not turn.active
	if not turn.set_mode(mode):
		return false
	combat_mode_changed.emit(mode)
	return true


## Alterna clássico ↔ simples (F3 / botão MODO). Retorna se trocou.
func toggle_combat_mode() -> bool:
	return set_combat_mode(TurnController.MODE_CLASSIC if turn.is_simple() else TurnController.MODE_SIMPLE)


## Recomeça a sala do zero (a interface chama depois que o jogador cai); some o checkpoint.
func restart() -> void:
	get_tree().reload_current_scene()


# --- Checkpoint (decisão 22) ---

## Salva ao entrar num checkpoint ainda não alcançado (fora da luta, vivo).
func check_checkpoints() -> void:
	if turn.active or player.hp <= 0:
		return
	for c in checkpoints():
		if not c.reached and c.contains(player.global_position if player.is_inside_tree() else player.position):
			save_checkpoint(c.get_id())


## Salva o estado atual como último checkpoint e avisa a interface.
func save_checkpoint(id: StringName) -> Dictionary:
	for c in checkpoints():
		if c.get_id() == id:
			c.reached = true
	checkpoint = SaveState.capture(self, id)
	checkpoint_reached.emit(id)
	return checkpoint


func has_checkpoint() -> bool:
	return not checkpoint.is_empty()


## Morreu: volta ao último checkpoint. Sem checkpoint, retorna false (use restart()).
func continue_from_checkpoint() -> bool:
	if not has_checkpoint():
		return false
	turn.abort()
	set_frozen(false)
	_grace = 0.0
	_no_ambush = 0.0
	SaveState.apply(self, checkpoint)
	return true


func checkpoints() -> Array:
	return get_tree().get_nodes_in_group(&"checkpoints") if is_inside_tree() else []


## Recria um infectado do retrato que morreu depois do checkpoint.
func respawn_infected(info: Dictionary) -> Infected:
	var old := $Actors.get_node_or_null(NodePath(String(info["id"])))
	if old:
		old.name = String(old.name) + "_down"  # ainda saindo da árvore
	var e := Infected.new()
	e.name = String(info["id"])
	e.kind = StringName(info.get("kind", "common"))
	e.position = SaveState.to_vec(info["pos"])
	$Actors.add_child(e)
	e.room = self
	e.setup(data.get("enemies", {}).get(String(e.kind), {}))
	e.spacing_px = float(data.get("encounter", {}).get("spacing_px", e.spacing_px))
	return e


## Começa o encontro a partir do infectado e (opcional) da ação do jogador que o provocou.
func begin_encounter(trigger: Infected, by: StringName = &"") -> void:
	var others: Array = []
	for e in infected_list():
		if e != trigger and Perception.joins_encounter(e.is_alert() and not e.lost_track, player.global_position.distance_to(e.global_position)):
			others.append(e)
	var kind := CombatRules.encounter_start(player_lit(), player.running, not seen_by_player(trigger), trigger.is_alert())
	if kind == &"ambush" and _no_ambush > 0.0:
		kind = &"contact"  # logo depois de fugir não há emboscada (QA A2)
	turn.start(kind, [trigger] + others)
	if hud:
		hud.select(trigger)
	if by == &"shoot" and turn.whose == &"player":
		turn.do_action(&"shoot", trigger)


## Tiro na exploração (a interface chama com o ponto mirado): em um infectado, abre o
## encontro e atira (se agir primeiro); no vazio, é um tiro no mundo (barulho de 200 px chama
## a luta). Tambor vazio com reserva: recarrega (enche o tambor). Retorna &"encounter",
## &"reload", &"dry" (clique seco: tambor e reserva vazios) ou &"shot".
func explore_shoot(point: Vector2) -> StringName:
	return _explore_shoot(infected_at(point))


## Tiro na exploração pelo joystick direito: vai no infectado da ajuda de mira, ou no vazio.
func explore_shoot_dir(dir: Vector2) -> StringName:
	if dir == Vector2.ZERO:
		return &""
	return _explore_shoot(aim_assist(dir))


func _explore_shoot(t: Infected) -> StringName:
	if turn.active or player.hp <= 0:
		return &""
	if t and player.global_position.distance_to(t.global_position) <= Perception.join_px:
		begin_encounter(t, &"shoot")
		return &"encounter"
	if player.mag <= 0:
		if player.reserve <= 0:
			return &"dry"
		var n := mini(player.mag_capacity - player.mag, player.reserve)
		player.mag += n
		player.reserve -= n
		return &"reload"
	player.mag -= 1
	emit_noise(player.global_position, NoiseEmitter.SHOT_PX, player)
	# Atirar chama a luta: o alerta mais próximo a até 200 px abre o encontro.
	var near: Infected = null
	for e in infected_list():
		var d := player.global_position.distance_to(e.global_position)
		if e.is_alert() and d <= Perception.join_px and (near == null or d < player.global_position.distance_to(near.global_position)):
			near = e
	if near:
		begin_encounter(near)
		return &"encounter"
	return &"shot"


## Mirar um infectado na exploração (botão direito; toque no infectado): abre o encontro
## (ataque surpresa se não alerta). Só dentro das faixas (até 200 px).
func explore_aim(point: Vector2, pick_px := 12.0) -> bool:
	if turn.active or player.hp <= 0:
		return false
	var t := infected_at(point, pick_px)
	if t and player.global_position.distance_to(t.global_position) <= Perception.join_px:
		begin_encounter(t, &"aim")
		return true
	return false


## Infectado mais perto da direção dada (cone de AIM_ASSIST_DEG, até 200 px, com linha de visão).
func aim_assist(dir: Vector2) -> Infected:
	var best: Infected = null
	var best_d := INF
	for e in infected_list():
		var v: Vector2 = e.global_position - player.global_position
		var d := v.length()
		if d > Perception.join_px or d < 0.5 or absf(rad_to_deg(dir.angle_to(v))) > AIM_ASSIST_DEG:
			continue
		if d < best_d and has_los(player.global_position, e.global_position):
			best = e
			best_d = d
	return best


## Algo para interagir por perto (nó do grupo "interactable" com interact(player)); nulo se não há.
func interactable_near() -> Node2D:
	var best: Node2D = null
	if turn.active or player.hp <= 0:
		return best
	for n in interactables():
		if not (n is Node2D) or not n.has_method(&"interact"):
			continue
		if n.has_method(&"can_interact") and not n.can_interact():
			continue
		var d := player.global_position.distance_to(n.global_position)
		if d <= INTERACT_PX and (best == null or d < player.global_position.distance_to(best.global_position)):
			best = n
	return best


## USAR na exploração: interage com o que estiver por perto. Retorna se havia algo.
func interact() -> bool:
	var n := interactable_near()
	if n == null:
		return false
	n.interact(player)
	return true


## Câmera enquadra o jogador e os infectados do encontro (T-040), deslizando sem mudar o
## zoom; fora da luta volta ao jogador. Retorna o deslocamento pedido.
func frame_encounter() -> Vector2:
	var cam: Camera2D = get_node_or_null(^"Actors/Player/Camera2D")
	if cam == null:
		return Vector2.ZERO
	var off := Vector2.ZERO
	if turn.active:
		var pts: Array = []
		for e in turn.participants:
			if is_instance_valid(e):
				pts.append(e.global_position)
		var half := get_viewport_rect().size / cam.zoom / 2.0
		off = CameraConfig.frame_offset(player.global_position, pts, half, CameraConfig.FRAME_MARGIN_PX, world_rect)
	if _cam_tween:
		_cam_tween.kill()
	_cam_tween = create_tween()
	_cam_tween.tween_property(cam, ^"offset", off, CameraConfig.FRAME_TWEEN_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return off


func _on_encounter_ended(result: StringName) -> void:
	frame_encounter()
	if result == &"fled":
		var enc: Dictionary = data.get("encounter", {})
		_grace = float(enc.get("flee_grace_s", 3))
		_no_ambush = float(enc.get("flee_no_ambush_s", 6))


# --- Mundo (usado por TurnController e infectados) ---

func infected_list() -> Array:
	return get_tree().get_nodes_in_group(&"infected")


func interactables() -> Array:
	return get_tree().get_nodes_in_group(&"interactable")


## Infectado no ponto: perto do pé (ponto de colisão) ou do corpo do sprite.
func infected_at(point: Vector2, pick_px := 12.0) -> Infected:
	var best: Infected = null
	var best_d := INF
	for e in infected_list():
		var d: float = minf(e.global_position.distance_to(point), (e.global_position + BODY_OFFSET).distance_to(point))
		if d <= pick_px and d < best_d:
			best = e
			best_d = d
	return best


func has_los(a: Vector2, b: Vector2) -> bool:
	var q := PhysicsRayQueryParameters2D.create(a, b, WALL_MASK)
	return get_world_2d().direct_space_state.intersect_ray(q).is_empty()


## Ponto iluminado pela lanterna ou por luz de cenário.
func is_lit(point: Vector2) -> bool:
	if player.flashlight_lights(point):
		return true
	for lamp in get_tree().get_nodes_in_group(&"scene_lights"):
		if lamp.lights(point):
			return true
	return false


## Jogador com luz: lanterna ligada ou sob luz de cenário.
func player_lit() -> bool:
	if player.flashlight_on:
		return true
	for lamp in get_tree().get_nodes_in_group(&"scene_lights"):
		if lamp.lights(player.global_position):
			return true
	return false


## O jogador vê o infectado: linha de visão e (luz nele ou penumbra bem perto).
func seen_by_player(e: Node2D) -> bool:
	if not has_los(player.global_position, e.global_position):
		return false
	return is_lit(e.global_position) or player.global_position.distance_to(e.global_position) <= 40.0


func emit_noise(origin: Vector2, radius: float, source: Node) -> void:
	NoiseEmitter.broadcast(self, origin, radius, source)


## Até onde o ator chega em linha reta antes de bater numa parede.
func move_actor(actor: Node2D, to: Vector2) -> Vector2:
	var from := actor.global_position
	var q := PhysicsRayQueryParameters2D.create(from, to, WALL_MASK)
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return to
	var back := (from - to).normalized() * 6.0
	var p: Vector2 = hit.position + back
	return p if from.distance_to(p) < from.distance_to(to) else from


## Monta a navegação a partir das paredes da cena (folga: raio do infectado + 1 px).
func build_nav() -> void:
	var walls := get_node_or_null(^"Walls")
	if walls == null:
		return
	nav = NavGrid.new()
	nav.build(world_rect, walls.rects, Infected.RADIUS + NAV_MARGIN_PX)


## Caminho que contorna paredes de from até to. Vazio: linha reta livre (ou sem navegação).
func nav_route(from: Vector2, to: Vector2) -> PackedVector2Array:
	if nav == null or nav.clear(from, to):
		return PackedVector2Array()
	return nav.path(from, to)


## Vetor de entrada (teclas/joysticks, na tela) → direção no mundo. No 2D é igual; a sala
## iso sobrescreve (ponto único de conversão).
func input_to_world(v: Vector2) -> Vector2:
	return v


## Ponto do mundo para onde a mira do mouse aponta (mouse no mundo). No 2D é o próprio
## ponto; a sala iso mede a partir do peito na tela.
func mouse_aim_point(mouse: Vector2) -> Vector2:
	return mouse


func set_frozen(frozen: bool) -> void:
	for e in infected_list():
		e.in_turn = frozen
