extends "res://tests/test_case.gd"
## Navegação dos infectados (T-025) e enquadramento do encontro (T-040).

## Parede horizontal entre o jogador (0, 0) e o infectado acima (0, -110).
const WALL := Rect2(-60, -76, 120, 12)
const AREA := Rect2(-200, -200, 400, 400)


class NavWorld extends RefCounted:
	var nav: NavGrid
	var infected: Array = []

	func has_los(a: Vector2, b: Vector2) -> bool:
		return nav.clear(a, b)

	func is_lit(_p: Vector2) -> bool:
		return true

	func player_lit() -> bool:
		return true

	func emit_noise(_o: Vector2, _r: float, _s: Node) -> void:
		pass

	## Como a sala: para antes da parede de verdade.
	func move_actor(a: Node2D, to: Vector2) -> Vector2:
		return to if not NavGrid._segment_hits(a.global_position, to, WALL) else a.global_position

	func nav_route(from: Vector2, to: Vector2) -> PackedVector2Array:
		return PackedVector2Array() if nav.clear(from, to) else nav.path(from, to)

	func infected_list() -> Array:
		return infected.filter(func(e): return is_instance_valid(e) and e.hp > 0)

	func set_frozen(f: bool) -> void:
		for e in infected_list():
			e.in_turn = f


## Sala mínima para o infectado na exploração (só o que next_point usa).
class NavRoom extends Node:
	var nav: NavGrid


func _nav() -> NavGrid:
	var n := NavGrid.new()
	n.build(AREA, [WALL], Infected.RADIUS + 1.0)
	return n


func _inside_wall(p: Vector2) -> bool:
	return WALL.grow(Infected.RADIUS - 0.5).has_point(p)


func test_path_goes_around_wall() -> void:
	var n := _nav()
	var from := Vector2(0, -110)
	var to := Vector2.ZERO
	assert_false(n.clear(from, to), "parede no meio")
	var pts := n.path(from, to)
	assert_false(pts.is_empty(), "achou caminho")
	assert_eq(pts[pts.size() - 1], to, "chega ao destino")
	var prev := from
	for p in pts:
		assert_false(NavGrid._segment_hits(prev, p, WALL), "trecho %s→%s não cruza a parede" % [prev, p])
		prev = p
	assert_true(NavGrid.length(from, pts) > 130.0, "contorna (mais longo que a reta)")
	assert_true(pts.size() <= 4, "caminho enxuto: %d pontos" % pts.size())


func test_clear_line_is_straight() -> void:
	var n := _nav()
	assert_eq(n.path(Vector2(100, -110), Vector2(100, 0)), PackedVector2Array([Vector2(100, 0)]))
	assert_eq(n.step(Vector2(100, -110), Vector2(100, 0), 30.0), Vector2(100, -80))


func test_step_never_crosses_wall() -> void:
	var n := _nav()
	var p := Vector2(0, -110)
	for i in 20:
		var q := n.step(p, Vector2.ZERO, 12.0)
		assert_false(NavGrid._segment_hits(p, q, WALL), "passo %d não atravessa" % i)
		p = q
	assert_true(p.length() < 1.0, "chegou: %s" % p)


func test_infected_walks_around_wall_in_exploration() -> void:
	var room := NavRoom.new()
	room.nav = _nav()
	var e := Infected.new()
	e.position = Vector2(0, -110)
	e._ready()
	e.room = room
	var goal := Vector2.ZERO
	var reached := false
	for i in 200:
		var p := e.next_point(goal, 1.0 / 30.0)
		e.position += (p - e.position).limit_length(2.0)
		assert_false(_inside_wall(e.position), "não entra na parede (%s)" % e.position)
		if e.position.distance_to(goal) < 1.0:
			reached = true
			break
	assert_true(reached, "chegou ao jogador/som: %s" % e.position)
	e.free()
	room.free()


func test_turn_advance_follows_path_with_distinct_spots() -> void:
	var data := CombatData.load_default()
	var world := NavWorld.new()
	world.nav = _nav()
	var player := Player.new()
	player._ready()
	player.setup(data)
	player.hp = 9999
	var tc := TurnController.new()
	tc.animate = false
	tc.rng.seed = 3
	tc.setup(world, player, data)
	var list: Array = []
	for x in [0.0, 22.0]:
		var e := Infected.new()
		e.position = Vector2(x, -110)
		e._ready()
		e.setup(data["enemies"]["common"])
		world.infected.append(e)
		list.append(e)
	tc.start(&"contact", list)
	for r in 6:
		if not tc.active:
			break
		tc.do_action(&"aim" if not player.aimed else &"flashlight")
		for e in list:
			assert_false(_inside_wall(e.position), "não dentro da parede: %s" % e.position)
	for e in list:
		assert_true(e.position.length() <= CombatRules.NEAR_PX, "chegou a Perto contornando: %s" % e.position)
		assert_true(e.position.length() >= CombatRules.CONTACT_PX - 1.0, "não em cima do jogador")
	assert_true(list[0].position.distance_to(list[1].position) >= tc.spacing_px() - 0.01, "vagas distintas")
	for n in list + [player, tc]:
		n.free()


func test_frame_offset_keeps_vertical_contact_on_screen() -> void:
	var half := Vector2(384, 216) / 0.8 / 2.0  # zoom 0.8: 240 × 135 px de mundo
	for dir in [-1.0, 1.0]:
		var foe := Vector2(0, 180.0 * dir)
		var off := CameraConfig.frame_offset(Vector2.ZERO, [foe], half)
		var view := Rect2(off - half, half * 2.0)
		var top := Vector2(0, -CameraConfig.SPRITE_TOP_PX)
		assert_true(view.has_point(foe) and view.has_point(foe + top), "infectado a 180 px (%+d) na tela" % int(dir))
		assert_true(view.has_point(Vector2.ZERO) and view.has_point(top), "jogador inteiro na tela")
		assert_true(absf(off.x) < 0.01, "só desloca na vertical")
	# Sem o deslocamento, o de cima fica fora (QA F2).
	assert_false(Rect2(-half, half * 2.0).has_point(Vector2(0, -180 - CameraConfig.SPRITE_TOP_PX)))


func test_frame_offset_player_stays_visible_when_group_too_big() -> void:
	var half := Vector2(240, 135)
	var off := CameraConfig.frame_offset(Vector2.ZERO, [Vector2(0, -400)], half)
	var view := Rect2(off - half, half * 2.0)
	assert_true(view.grow(-CameraConfig.FRAME_MARGIN_PX + 0.01).has_point(Vector2(0, -CameraConfig.SPRITE_TOP_PX)), "jogador fica")
	assert_true(view.grow(-CameraConfig.FRAME_MARGIN_PX + 0.01).has_point(Vector2.ZERO))


func test_frame_offset_respects_camera_limits() -> void:
	# Jogador perto da borda de baixo do mundo: o Camera2D prende o centro e só depois soma
	# o offset; o enquadramento tem de partir do centro preso.
	var half := Vector2(240, 135)
	var bounds := Rect2(0, 0, 960, 480)
	var player := Vector2(880, 455)
	var foe := Vector2(880, 280)
	var off := CameraConfig.frame_offset(player, [foe], half, CameraConfig.FRAME_MARGIN_PX, bounds)
	var center := CameraConfig.clamp_center(player, bounds, half) + off
	var view := Rect2(center - half, half * 2.0)
	var top := Vector2(0, -CameraConfig.SPRITE_TOP_PX)
	assert_true(view.has_point(player) and view.has_point(player + top), "jogador na tela: centro %s" % center)
	assert_true(view.has_point(foe + top), "infectado na tela")
