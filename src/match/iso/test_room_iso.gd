class_name TestRoomIso
extends "res://src/match/test_room.gd"
## Sala de teste isométrica (T-045, decisão 30): a mesma sala e a mesma lógica do 2D (cena
## herdada de test_room.tscn), em coordenadas do mundo. Só a apresentação muda:
## - IsoCamera põe a projeção 2:1 no canvas (mundo → tela); chão, luzes, sombras, ondas de som
##   e marcas do turno saem projetados sozinhos; mouse e GameUi convertem pela mesma transformação.
## - Paredes em blocos (IsoWalls), chão em losangos (iso_floor.gd); o Walls do 2D segue dando
##   colisão, navegação e oclusores de luz, sem desenhar.
## - Atores: IsoActorView (desenho em px de tela, separado do corpo) e z_index pela profundidade.
## - Chuva em camada de tela.

const LIGHT_Z := 4096  # faixa z das luzes: cobre o chão e toda a profundidade iso
const RINGS_Z := 3500
const OVERLAY_Z := 3600
const RAIN_LAYER := 1  # acima do mundo, abaixo da GameUi (10)

@onready var iso_cam: IsoCamera = $IsoCamera
@onready var iso_walls: IsoWalls = $IsoWalls


func _ready() -> void:
	super()
	$Actors.y_sort_enabled = false  # ordem pela profundidade iso (z_index), não pelo y do mundo
	iso_cam.target = player
	iso_cam.bounds = IsoMath.screen_bounds(world_rect)
	iso_walls.setup($Walls.rects, player)
	$Rings.z_index = RINGS_Z
	overlay.z_index = OVERLAY_Z
	for lamp in get_tree().get_nodes_in_group(&"scene_lights"):
		lamp.z_index = IsoMath.z_for(lamp.global_position)
	for a in $Actors.get_children():
		if a is Node2D:
			IsoActorView.attach(a)
	fit_lights()
	var rain := get_node_or_null(^"Rain")
	if rain:
		var layer := CanvasLayer.new()
		layer.name = &"ScreenFx"
		layer.layer = RAIN_LAYER
		add_child(layer)
		rain.reparent(layer, false)
	iso_cam.apply()


## Luzes alcançam toda a faixa de z da profundidade iso (o padrão é ±1024).
func fit_lights() -> void:
	for l in find_children("*", "Light2D", true, false):
		l.range_z_min = -LIGHT_Z
		l.range_z_max = LIGHT_Z


## Entrada na tela → mundo (ponto único; IsoMath.input_to_world).
func input_to_world(v: Vector2) -> Vector2:
	return IsoMath.input_to_world(v)


## Mira do mouse medida do peito do jogador na tela (como o tracinho da mira), não do pé:
## apontar o corpo de um infectado mira nele. Volta como ponto do mundo para Player.aim_at.
func mouse_aim_point(mouse: Vector2) -> Vector2:
	return mouse - IsoMath.to_world(IsoActorView.CHEST)


## Pontos do mundo de um círculo de raio r em volta de center (a interface projeta cada um:
## na sala iso os anéis de distância e do recuo viram elipses). Só a sala iso tem este método.
func ring_points(center: Vector2, r: float, segments := 48) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in segments + 1:
		out.append(center + Vector2.from_angle(TAU * i / segments) * r)
	return out


## Joystick direito: a direção vem da tela.
func explore_shoot_dir(dir: Vector2) -> StringName:
	return super(input_to_world(dir))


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


## Recria o infectado (checkpoint) já com a vista iso.
func respawn_infected(info: Dictionary) -> Infected:
	var e := super(info)
	IsoActorView.attach(e)
	return e


## Enquadramento do encontro (T-040) na tela: mesma conta, com pontos projetados.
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
