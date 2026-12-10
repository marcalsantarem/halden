extends "res://tests/test_case.gd"
## Campanha (T-052): mundo do prólogo por dados (data/mundo/prologo.json + kit iso), colisão,
## ordem por profundidade das faixas, fachada semitransparente e a cena com a GameUi.


func _map() -> WorldMap:
	return WorldMap.load_file()


func _solid_at(rects: Array, p: Vector2) -> bool:
	for r: Rect2 in rects:
		if r.has_point(p):
			return true
	return false


func test_prologue_map_loads() -> void:
	var m := _map()
	assert_eq(m.errors.size(), 0, "peças e chão existem no kit: %s" % [m.errors])
	assert_eq(m.world_rect, Rect2(0, 0, 46 * 16, 42 * 16))
	assert_eq(m.floor_cells.size(), 46 * 42, "chão em todas as células")
	assert_true(m.buildings.has("lanchonete") and m.buildings.has("motel"))
	assert_true(m.lights.size() >= 4, "postes e lâmpadas")
	assert_true(m.world_rect.has_point(m.spawn))
	assert_false(_solid_at(m.solid_rects(), m.spawn), "jogador começa livre")
	var kit := IsoKit.load_file()
	var names := {}
	for p in m.pieces:
		names[p["peca"]] = true
	for f in m.floor_cells:
		names[f["peca"]] = true
	for n in names:
		assert_not_null(kit.texture(n), "textura de " + n)


func test_walls_by_edge_doors_open() -> void:
	var m := _map()
	var rects := m.solid_rects()
	# Lanchonete: fachada (borda y = 18) com porta na célula 11; parede lisa na 10.
	assert_false(_solid_at(rects, Vector2(11.5 * 16, 18 * 16 + 2)), "porta da lanchonete aberta")
	assert_true(_solid_at(rects, Vector2(10.5 * 16, 18 * 16 + 2)), "parede ao lado da porta")
	assert_true(_solid_at(rects, Vector2(8.5 * 16, 18 * 16 + 2)), "janela é sólida")
	# Motel: portas dos três quartos na borda y = 7.
	for x in [6, 12, 18]:
		assert_false(_solid_at(rects, Vector2((x + 0.5) * 16, 7 * 16 + 2)), "porta do quarto %d" % x)
	# Canto fecha o encontro da fachada com a lateral.
	assert_true(_solid_at(rects, Vector2(18 * 16 + 1, 18 * 16 + 1)), "canto da lanchonete")
	# Bordas invisíveis em volta do mundo.
	assert_true(_solid_at(rects, Vector2(-2, 100)) and _solid_at(rects, Vector2(100, m.world_rect.end.y + 2)))


func test_wall_piece_faces() -> void:
	var m := _map()
	var by_pos := {}
	for p in m.pieces:
		by_pos[[p["peca"].get_slice("_", 0), p["pos"]]] = p
	var front: Dictionary = by_pos.get(["parede", Vector2(11, 18) * 16], {})
	assert_eq(front.get("peca"), "parede_lanchonete_ext_porta_x")
	assert_true(front.get("front", false), "fachada é frente")
	var back: Dictionary = by_pos.get(["parede", Vector2(16, 10) * 16], {})
	assert_eq(back.get("peca"), "parede_lanchonete_int_porta_x")
	assert_false(back.get("front", true))
	var side: Dictionary = by_pos.get(["parede", Vector2(22, 4) * 16], {})
	assert_eq(side.get("peca"), "parede_motel_ext_janela_y")


func test_merge_rects() -> void:
	var rs: Array[Rect2] = [Rect2(0, 0, 16, 4), Rect2(16, 0, 16, 4), Rect2(32, 0, 16, 4), Rect2(0, 20, 4, 16), Rect2(0, 36, 4, 16), Rect2(100, 100, 5, 5)]
	var out := WorldMap.merge_rects(rs)
	assert_eq(out.size(), 3)
	assert_true(out.has(Rect2(0, 0, 48, 4)) and out.has(Rect2(0, 20, 4, 32)))


func test_strip_depth_sorts_actor_along_thin_wall() -> void:
	# Parede _x de (0, 0) a (64, 4). Ator na frente (y = 10) e atrás (y = -6), em vários x:
	# toda faixa que cobre o sprite dele (±12 px de tela) ordena certo.
	var box := Rect2(0, 0, 64, 4)
	for fx in [0.0, 7.0, 20.0, 33.0, 50.0, 64.0]:
		for front in [true, false]:
			var foot := Vector2(fx, 10.0 if front else -6.0)
			var sx := IsoMath.to_screen(foot).x
			var col := sx - 8.0
			while col <= sx + 8.0:
				if col >= box.position.x - box.end.y and col <= box.end.x - box.position.y:
					var wz := IsoMath.z_for(Vector2(IsoTiles.column_depth(box, col), 0))
					var az := IsoMath.z_for(foot)
					assert_true(az > wz if front else az < wz, "x %s frente %s coluna %s" % [fx, front, col])
				col += 4.0


func test_column_depth_middle_of_box() -> void:
	var box := Rect2(0, 0, 16, 4)
	assert_true(is_equal_approx(IsoTiles.column_depth(box, 8.0), 12.0))
	# Fora da caixa: usa a coluna mais perto.
	assert_true(is_equal_approx(IsoTiles.column_depth(box, 100.0), IsoTiles.column_depth(box, 16.0)))


func test_facade_fades_inside_building() -> void:
	var p := IsoTiles.Piece.new()
	p.building = "lanchonete"
	p.front = true
	p.depth = 0.0
	var far := Rect2(-1000, -1000, 1, 1)
	assert_true(IsoTiles.fades(p, 9999.0, far, "lanchonete"), "fachada some dentro do prédio")
	assert_false(IsoTiles.fades(p, 9999.0, far, ""), "fora: opaca")
	assert_false(IsoTiles.fades(p, 9999.0, far, "motel"), "outro prédio: opaca")
	p.front = false
	p.tall = true
	p.depth = 100.0
	p.screen_rect = Rect2(0, 0, 32, 80)
	assert_true(IsoTiles.fades(p, 50.0, Rect2(10, 10, 20, 20), ""), "parede alta na frente do sprite")
	assert_false(IsoTiles.fades(p, 150.0, Rect2(10, 10, 20, 20), ""), "atrás do jogador: opaca")
	p.free()


func test_campaign_scene_builds_world() -> void:
	var main: Node = load("res://src/core/campanha.tscn").instantiate()
	var ui := main.get_node_or_null("GameUi")
	assert_not_null(ui)
	if ui:
		assert_eq(ui.get(&"room_path"), NodePath("../Campaign"))
	var world := main.get_node("Campaign")
	assert_true(world is CampaignWorld and world is TestRoom, "reaproveita a sala de teste")
	for path in ["Walls", "IsoTiles", "Actors/Player", "TurnController", "DebugHud", "TurnOverlay", "ScreenFx/Rain", "IsoCamera", "CanvasModulate"]:
		assert_not_null(world.get_node_or_null(path), path)
	assert_true(world.get_node_or_null("IsoWalls") == null and world.get_node_or_null("Floor") == null, "desenho só pelo kit")
	assert_eq(world.get_node("Actors").get_child_count(), 1, "sem infectados")
	main.free()


func test_tiles_from_map() -> void:
	var m := _map()
	var kit := IsoKit.load_file()
	var tiles := IsoTiles.new()
	tiles.setup(m, kit, null)
	assert_eq(tiles.pieces.size(), m.pieces.size(), "uma peça por item do mapa")
	assert_eq(tiles.floor_layer.items.size(), m.floor_cells.size())
	assert_eq(tiles.transform, IsoMath.inverse_basis(), "desenha em px de tela")
	# Item sobre o balcão vai logo depois dele (mesma célula).
	var counter: IsoTiles.Piece = null
	var register: IsoTiles.Piece = null
	for p in tiles.pieces:
		if p.name.begins_with("balcao_x_144_192"):
			counter = p
		elif p.name.begins_with("caixa_registradora"):
			register = p
	assert_not_null(counter)
	assert_not_null(register)
	if counter and register:
		var s: Sprite2D = register.get_child(2)
		var c: Sprite2D = counter.get_child(2)
		assert_true(s.z_index > c.z_index, "caixa por cima do balcão")
		assert_eq(c.light_mask, 2, "luz sem sombra")
	tiles.free()


func test_menu_campaign_available() -> void:
	assert_true(ResourceLoader.exists(MainMenu.SCENE_CAMPAIGN), "botão CAMPANHA abre a cena")
