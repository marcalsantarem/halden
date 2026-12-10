extends "res://tests/test_case.gd"
## Sala iso (T-045): cena carrega com a mesma API e estrutura da 2D, ordenação das paredes,
## parede semitransparente, vista separada do corpo e escolha do infectado pela tela.


class Room extends "res://src/match/iso/test_room_iso.gd":
	var infected: Array = []

	func infected_list() -> Array:
		return infected


func test_iso_scene_loads_with_same_structure() -> void:
	var room: Node = load("res://src/match/iso/test_room_iso.tscn").instantiate()
	var base: Node = load("res://src/match/test_room.tscn").instantiate()
	for path in ["TurnController", "Actors/Player", "Actors/Player/Camera2D", "Walls", "Floor",
			"Rings", "Checkpoints", "TurnOverlay", "DebugHud", "Rain", "IsoWalls", "IsoCamera"]:
		assert_not_null(room.get_node_or_null(path), path)
	assert_eq(room.get_node("Actors").get_child_count(), base.get_node("Actors").get_child_count(), "mesmos atores")
	assert_eq(room.get_node("Walls").rects, base.get_node("Walls").rects, "mesmo layout")
	assert_eq(room.get_node("Floor").areas, base.get_node("Floor").areas, "mesmo chão")
	assert_false(room.get_node("Actors/Player/Camera2D").enabled, "câmera iso no lugar do Camera2D")
	assert_true(room is TestRoomIso)
	room.free()
	base.free()


func test_iso_room_exposes_same_api() -> void:
	var base: GDScript = load("res://src/match/test_room.gd")
	var iso: GDScript = load("res://src/match/iso/test_room_iso.gd")
	var names := {}
	for m in iso.get_script_method_list():
		names[m["name"]] = true
	for m in base.get_script_method_list():
		assert_true(names.has(m["name"]), "método %s" % m["name"])
	var signals := {}
	for s in iso.get_script_signal_list():
		signals[s["name"]] = true
	for s in base.get_script_signal_list():
		assert_true(signals.has(s["name"]), "sinal %s" % s["name"])


func test_main_iso_binds_ui_to_room() -> void:
	var main: Node = load("res://src/core/main_iso.tscn").instantiate()
	var ui := main.get_node_or_null("GameUi")
	assert_not_null(main.get_node_or_null("TestRoom"))
	assert_not_null(ui)
	if ui:
		assert_eq(ui.get(&"room_path"), NodePath("../TestRoom"))
	assert_true(main.get_node("TestRoom") is TestRoomIso)
	main.free()


func test_wall_cells_cover_rect() -> void:
	var r := Rect2(320, 12, 280, 88)
	var cells := IsoWalls.split(r)
	var area := 0.0
	for c in cells:
		assert_true(c.size.x <= IsoWalls.CELL + 0.001 and c.size.y <= IsoWalls.CELL + 0.001)
		assert_true(r.encloses(c.grow(-0.001)))
		area += c.get_area()
	assert_true(absf(area - r.get_area()) < 0.01, "células cobrem o retângulo")


func test_actor_sorts_against_wall_cell() -> void:
	# Ator (raio 5) fora da célula: na frente se passou da face +X ou +Y; atrás se antes de -X/-Y.
	var cell := Rect2(100, 100, 16, 16)
	var cz := IsoMath.z_for(cell.get_center())
	for foot in [Vector2(121, 108), Vector2(108, 121), Vector2(121, 121), Vector2(121, 96)]:
		assert_true(IsoMath.z_for(foot) > cz, "na frente: %s" % foot)
	for foot in [Vector2(95, 108), Vector2(108, 95), Vector2(95, 95), Vector2(95, 120)]:
		assert_true(IsoMath.z_for(foot) < cz, "atrás: %s" % foot)


func test_wall_between_camera_and_player_fades() -> void:
	# Parede da sala (12, 240)-(130, 252); jogador logo ao norte dela: a parede o cobre.
	var wall := Rect2(12, 240, 118, 12)
	var cells := IsoWalls.split(wall)
	var hidden := cells.filter(func(c): return IsoWalls.occludes(c, Vector2(70, 228)))
	assert_true(hidden.size() > 0, "parede na frente fica semitransparente")
	var behind := cells.filter(func(c): return IsoWalls.occludes(c, Vector2(70, 270)))
	assert_eq(behind.size(), 0, "parede atrás do jogador fica opaca")
	var far := cells.filter(func(c): return IsoWalls.occludes(c, Vector2(400, 228)))
	assert_eq(far.size(), 0, "longe na tela: opaca")


func test_actor_view_takes_drawing_not_body() -> void:
	var body := CharacterBody2D.new()
	var shape := CollisionShape2D.new()
	var light := PointLight2D.new()
	var sprite := Sprite2D.new()
	body.add_child(shape)
	body.add_child(light)
	body.add_child(sprite)
	body.position = Vector2(80, 170)
	var v := IsoActorView.attach(body)
	assert_eq(sprite.get_parent(), v, "sprite vai para a vista (tela)")
	assert_eq(shape.get_parent(), body, "colisão fica no corpo (mundo)")
	assert_eq(light.get_parent(), body, "luz fica no corpo (projetada)")
	assert_eq(IsoActorView.attach(body), v, "uma vista só")
	assert_eq(body.z_index, IsoMath.z_for(body.position))
	assert_true(((IsoMath.transform() * v.transform).basis_xform(Vector2(3, 4)) - Vector2(3, 4)).length() < 0.001, "vista sem distorção")
	body.free()


func test_infected_picked_by_screen_body() -> void:
	var room := Room.new()
	var e := Infected.new()
	e.position = Vector2(300, 300)
	room.infected = [e]
	# Clique no corpo do sprite (20 px acima do pé, na tela) acha o infectado.
	var body_click := IsoMath.to_world(IsoMath.to_screen(e.position) + Vector2(0, -20))
	assert_eq(room.infected_at(body_click, 12.0), e)
	assert_eq(room.infected_at(e.position + Vector2(40, 0), 12.0), null)
	# Entrada da tela vira mundo projetado.
	assert_true((IsoMath.to_screen(room.input_to_world(Vector2(0, -1))).normalized() - Vector2(0, -1)).length() < 0.001)
	e.free()
	room.free()
