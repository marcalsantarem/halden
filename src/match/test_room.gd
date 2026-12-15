class_name TestRoom
extends Node2D
## Sala de teste (decisão 7; T-045, T-055): exploração com luz e som e entrada no modo turno,
## em visão isométrica. É também o "mundo" do TurnController (has_los, is_lit, emit_noise,
## move_actor...). Lógica em coordenadas do mundo; só a apresentação é projetada:
## - IsoCamera põe a projeção 2:1 no canvas (mundo → tela); chão, luzes, sombras, ondas de som
##   e marcas do turno saem projetados sozinhos; mouse e GameUi convertem pela mesma transformação.
## - Paredes em blocos (IsoWalls), chão em losangos (iso_floor.gd); o Walls dá colisão,
##   navegação e oclusores de luz, sem desenhar.
## - Atores: IsoActorView (desenho em px de tela, separado do corpo) e z_index pela profundidade.
## - Chuva em camada de tela (ScreenFx).

const WALL_MASK := 1
const INTERACT_PX := 24.0  # USAR acende com algo do grupo "interactable" até aqui
const AIM_ASSIST_DEG := 15.0  # ajuda de mira do joystick direito (GDD 3)
const BODY_OFFSET := Vector2(0, -20)  # meio do corpo do sprite em relação ao pé (px de tela)
const NAV_MARGIN_PX := 1.0  # folga extra da navegação além do raio do infectado
const LIGHT_Z := 4096  # faixa z das luzes: cobre o chão e toda a profundidade iso
const RINGS_Z := 3500
const OVERLAY_Z := 3600

@export var night := true
@export var world_rect := Rect2(0, 0, 960, 480)
## Inventário inicial do CombatData (sala de teste: "resources"; CAMPANHA: "start_act1").
@export var loadout := "resources"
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
@onready var iso_cam: IsoCamera = get_node_or_null(^"IsoCamera")
@onready var iso_walls: IsoWalls = get_node_or_null(^"IsoWalls")

var data: Dictionary = {}
var _grace := 0.0  # depois de fugir: sem novo gatilho
var _no_ambush := 0.0  # depois de fugir: encontro reabre como contato, sem emboscada
## Último checkpoint (SaveState.capture), só em memória; vazio se nenhum.
var checkpoint: Dictionary = {}
## Grade de navegação dos infectados (T-025); nula fora da cena (testes com mundo dublê).
var nav: NavGrid = null


func _ready() -> void:
	data = combat_data()
	Perception.configure(data.get("encounter", {}))
	build_nav()
	$CanvasModulate.color = LightConfig.ambient(LightConfig.get_default(), night)
	player.room = self
	player.setup(data, loadout)
	for lamp in get_tree().get_nodes_in_group(&"scene_lights"):
		lamp.room = self
	var enemies: Dictionary = data.get("enemies", {})
	for e in infected_list():
		e.room = self
		e.setup(Infected.stats_for(enemies, e.kind))
		e.spacing_px = float(data.get("encounter", {}).get("spacing_px", e.spacing_px))
	setup_view()
	turn.setup(self, player, data)
	turn.encounter_ended.connect(_on_encounter_ended)
	turn.encounter_started.connect(func(_k): frame_encounter())
	turn.turn_changed.connect(func(w): if w == &"player": frame_encounter())
	hud.setup(self)
	overlay.setup(self)
	hud.set_process_unhandled_input(false)  # teclas de depuração 0–9/Tab/clique desligadas
	set_debug(debug_overlay)
	MatchAudio.attach(self)  # T-110: sons da partida


## Números do combate da sala (a CAMPANHA troca pelos do Ato II, T-137).
func combat_data() -> Dictionary:
	return CombatData.load_default()


## T-137 (roteiro 2.4, decisão 72): comuns mais lentos e menos atentos de dia (Infected). Só nos
## mapas da CAMPANHA (CampaignWorld); a sala de teste segue como antes.
func slow_by_day() -> bool:
	return false


## Apresentação iso: câmera, paredes em blocos, profundidade (z) e vista dos atores.
func setup_view() -> void:
	iso_cam.target = player
	iso_cam.bounds = IsoMath.screen_bounds(world_rect)
	if iso_walls:
		iso_walls.setup($Walls.rects, player)
	$Rings.z_index = RINGS_Z
	overlay.z_index = OVERLAY_Z
	for lamp in get_tree().get_nodes_in_group(&"scene_lights"):
		lamp.z_index = IsoMath.z_for(lamp.global_position)
	for a in $Actors.get_children():
		if a is Node2D:
			IsoActorView.attach(a)
	fit_lights()
	iso_cam.apply()


## Luzes alcançam toda a faixa de z da profundidade iso (o padrão é ±1024).
func fit_lights() -> void:
	for l in find_children("*", "Light2D", true, false):
		l.range_z_min = -LIGHT_Z
		l.range_z_max = LIGHT_Z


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
	e.setup(Infected.stats_for(data.get("enemies", {}), e.kind))
	e.spacing_px = float(data.get("encounter", {}).get("spacing_px", e.spacing_px))
	IsoActorView.attach(e)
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


## Tiro na exploração pelo joystick direito (direção na tela): vai no infectado da ajuda de
## mira, ou no vazio.
func explore_shoot_dir(dir: Vector2) -> StringName:
	if dir == Vector2.ZERO:
		return &""
	return _explore_shoot(aim_assist(input_to_world(dir)))


func _explore_shoot(t: Infected) -> StringName:
	var r := _explore_shoot_result(t)
	var sound := MatchAudio.explore_shot_sound(r)
	if sound != "":
		Audio.play(sound, MatchAudio.pos_of(player))
	return r


func _explore_shoot_result(t: Infected) -> StringName:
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
		player.play_action(&"reload")
		return &"reload"
	player.mag -= 1
	player.play_action(&"shoot")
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
	var t := aim_target_at(point, pick_px)
	if t:
		begin_encounter(t, &"aim")
		return true
	return false


## T-122: o infectado que explore_aim miraria aqui, sem abrir o encontro (nulo se nenhum).
func aim_target_at(point: Vector2, pick_px := 12.0) -> Infected:
	if turn.active or player.hp <= 0:
		return null
	var t := infected_at(point, pick_px)
	if t and player.global_position.distance_to(t.global_position) <= Perception.join_px:
		return t
	return null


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
	if turn.active or player.hp <= 0 or player.locked:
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
	return interact_with(interactable_near())


## Interage com n (o alvo do USAR). Retorna se interagiu.
func interact_with(n: Node2D) -> bool:
	if n == null:
		return false
	player.play_action(&"use")
	n.interact(player)
	return true


## Toque no objeto (T-058): o alvo atual do USAR, se o ponto cai nele (medido na tela, como
## infected_at). Nulo se não há alvo ou o toque foi longe.
func interactable_at(point: Vector2, pick_px := 18.0) -> Node2D:
	var n := interactable_near()
	if n == null:
		return null
	var sp := IsoMath.to_screen(point)
	var foot := IsoMath.to_screen(n.global_position)
	return n if minf(foot.distance_to(sp), (foot + BODY_OFFSET).distance_to(sp)) <= pick_px else null


## Câmera enquadra o jogador e os infectados do encontro (T-040) na tela, deslizando sem
## mudar o zoom; fora da luta volta ao jogador. Retorna o deslocamento pedido (px de tela).
func frame_encounter() -> Vector2:
	if iso_cam == null:
		return Vector2.ZERO
	var off := Vector2.ZERO
	if turn.active:
		var pts: Array = []
		for e in turn.participants:
			if is_instance_valid(e):
				pts.append(IsoMath.to_screen(e.global_position))
		off = CameraConfig.frame_offset(IsoMath.to_screen(player.global_position), pts,
			iso_cam.half_view(), CameraConfig.FRAME_MARGIN_PX, iso_cam.bounds)
	iso_cam.slide_to(off)
	return off


func _on_encounter_ended(result: StringName) -> void:
	frame_encounter()
	if result == &"fled":
		var enc: Dictionary = data.get("encounter", {})
		_grace = float(enc.get("flee_grace_s", 3))
		_no_ambush = float(enc.get("flee_no_ambush_s", 6))


# --- Mundo (usado por TurnController e infectados) ---

func infected_list() -> Array:
	return get_tree().get_nodes_in_group(&"infected") if is_inside_tree() else []


func interactables() -> Array:
	return get_tree().get_nodes_in_group(&"interactable")


## Infectado no ponto: perto do pé ou do corpo do sprite, medido na tela (o corpo fica acima
## do pé na tela, não no mundo).
func infected_at(point: Vector2, pick_px := 12.0) -> Infected:
	var best: Infected = null
	var best_d := INF
	var sp := IsoMath.to_screen(point)
	for e in infected_list():
		var foot := IsoMath.to_screen(e.global_position)
		var d: float = minf(foot.distance_to(sp), (foot + BODY_OFFSET).distance_to(sp))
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


## Vetor de entrada (teclas/joysticks, na tela) → direção no mundo (ponto único de
## conversão; IsoMath.input_to_world).
func input_to_world(v: Vector2) -> Vector2:
	return IsoMath.input_to_world(v)


## Mira do mouse medida do peito do jogador na tela (como o tracinho da mira), não do pé:
## apontar o corpo de um infectado mira nele. Volta como ponto do mundo para Player.aim_at.
func mouse_aim_point(mouse: Vector2) -> Vector2:
	return mouse - IsoMath.to_world(IsoActorView.CHEST)


## Pontos do mundo de um círculo de raio r em volta de center (a interface projeta cada um:
## os anéis de distância e do recuo viram elipses).
func ring_points(center: Vector2, r: float, segments := 48) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in segments + 1:
		out.append(center + Vector2.from_angle(TAU * i / segments) * r)
	return out


func set_frozen(frozen: bool) -> void:
	for e in infected_list():
		e.in_turn = frozen
