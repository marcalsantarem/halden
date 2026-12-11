extends "res://tests/test_case.gd"
## Campanha (T-052; v2 na T-067): mundo do prólogo por dados (data/mundo/prologo.json + kit iso
## v2), colisão, navegação, decalques, telhado, ordem por profundidade das faixas, fachada
## semitransparente e a cena com a GameUi.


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
	assert_eq(m.world_rect, Rect2(0, 0, 100 * 16, 62 * 16))
	assert_eq(m.floor_cells.size(), 100 * 62, "chão em todas as células")
	assert_true(m.buildings.has("lanchonete") and m.buildings.has("motel"))
	assert_true(m.lights.size() >= 4, "postes e lâmpadas")
	assert_true(m.world_rect.has_point(m.spawn))
	assert_false(_solid_at(m.solid_rects(), m.spawn), "jogador começa livre")
	var kit := IsoKit.load_file()
	var names := {}
	for p in m.pieces:
		names[p["peca"]] = true
	for f in m.floor_cells + m.decals:
		names[f["peca"]] = true
	for n in names:
		assert_not_null(kit.texture(n), "textura de " + n)


func test_walls_by_edge_doors_open() -> void:
	var m := _map()
	var rects := m.solid_rects()
	# Lanchonete: fachada (borda y = 32) com porta na célula 33; parede lisa na 34.
	assert_false(_solid_at(rects, Vector2(33.5 * 16, 32 * 16 + 2)), "porta da lanchonete aberta")
	assert_true(_solid_at(rects, Vector2(34.5 * 16, 32 * 16 + 2)), "parede ao lado da porta")
	assert_true(_solid_at(rects, Vector2(35.5 * 16, 32 * 16 + 2)), "janela é sólida")
	assert_true(_solid_at(rects, Vector2(38.5 * 16, 22 * 16 + 2)), "porta dos fundos fechada (T-079)")
	# Motel: portas na borda y = 10; aberta só a da recepção (35), que leva ao interior (T-079).
	for x in range(11, 38, 4):
		var open := x == 35
		assert_eq(_solid_at(rects, Vector2((x + 0.5) * 16, 10 * 16 + 2)), not open, "porta do quarto %d" % x)
		assert_true(_solid_at(rects, Vector2((x + 1.5) * 16, 10 * 16 + 2)), "parede ao lado do quarto %d" % x)
	# Canto fecha o encontro da fachada com a lateral.
	assert_true(_solid_at(rects, Vector2(42 * 16 + 1, 32 * 16 + 1)), "canto da lanchonete")
	# Pilares da passarela (colisão extra) e carros/escada (peças grandes) sólidos.
	assert_true(_solid_at(rects, Vector2(10 * 16 + 2, 12.75 * 16 + 2)), "pilar da passarela")
	assert_true(_solid_at(rects, Vector2(68 * 16, 44 * 16)), "picape do protagonista")
	assert_true(_solid_at(rects, Vector2(6 * 16, 11 * 16)), "escada do motel")
	# Bordas invisíveis em volta do mundo.
	assert_true(_solid_at(rects, Vector2(-2, 100)) and _solid_at(rects, Vector2(100, m.world_rect.end.y + 2)))


func test_wall_piece_faces() -> void:
	var m := _map()
	var by_pos := {}
	for p in m.pieces:
		by_pos[[p["peca"].get_slice("_", 0), p["pos"]]] = p
	var front: Dictionary = by_pos.get(["parede", Vector2(33, 32) * 16], {})
	assert_eq(front.get("peca"), "parede_lanchonete_ext_porta_x")
	assert_true(front.get("front", false), "fachada é frente")
	var back: Dictionary = by_pos.get(["parede", Vector2(38, 22) * 16], {})
	assert_eq(back.get("peca"), "parede_lanchonete_int_porta_x")
	assert_false(back.get("front", true))
	var side: Dictionary = by_pos.get(["parede", Vector2(38, 6) * 16], {})
	assert_eq(side.get("peca"), "parede_motel_ext_janela_y")
	# "especiais": tábuas e janela quebrada.
	assert_eq(by_pos.get(["parede", Vector2(28, 32) * 16], {}).get("peca"), "parede_lanchonete_ext_tabuas_x")
	assert_eq(by_pos.get(["parede", Vector2(21, 10) * 16], {}).get("peca"), "parede_motel_ext_janela_quebrada_x")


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
	assert_eq(tiles.floor_layer.items.size(), m.floor_cells.size() + m.decals.size(), "chão e decalques juntos")
	assert_eq(tiles.transform, IsoMath.inverse_basis(), "desenha em px de tela")
	# Árvore de 1 célula: faixas de mesmo z juntas (poucos sprites).
	for p in tiles.pieces:
		if p.name.begins_with("pinheiro_a"):
			assert_true(p.get_child_count() <= 4, "pinheiro com %d sprites" % p.get_child_count())
			break
	tiles.free()
	# Item sobre o balcão vai logo depois dele (mesma célula); o balcão está na lanchonete (T-079).
	m = WorldMap.load_file(WorldMap.path_for("lanchonete"))
	tiles = IsoTiles.new()
	tiles.setup(m, kit, null)
	var counter: IsoTiles.Piece = null
	var register: IsoTiles.Piece = null
	for p in tiles.pieces:
		if p.name.begins_with("balcao_x_48_160"):
			counter = p
		elif p.name.begins_with("caixa_registradora"):
			register = p
	assert_not_null(counter)
	assert_not_null(register)
	if counter and register:
		assert_true(_max_z(register) > _max_z(counter), "caixa por cima do balcão")
		assert_eq((counter.get_child(0) as Sprite2D).light_mask, 2, "luz sem sombra")
	tiles.free()


func _max_z(p: Node) -> int:
	var z := -99999
	for c: Sprite2D in p.get_children():
		z = maxi(z, c.z_index)
	return z


func test_decals_roofs_and_raised_pieces() -> void:
	var m := _map()
	assert_true(m.decals.size() >= 10, "decalques de chão")
	for p in m.pieces:
		assert_false(String(p["peca"]).begins_with("decal_"), "decalque não entra nas peças")
	var roofs := {}
	for p in m.pieces:
		if p["roof"]:
			roofs[p["predio"]] = true
		if String(p["peca"]).begins_with("telhado_motel"):
			assert_true(p["roof"] and p["predio"] == "motel", "telhado do motel")
	assert_true(roofs.has("motel") and roofs.has("lanchonete"), "telhados dos dois prédios")
	# Peça elevada ordena pela borda da frente: acima do meio da caixa.
	var box := Rect2(0, 0, 16, 100)
	assert_true(IsoTiles.column_front(box, 0.0) > IsoTiles.column_depth(box, 0.0))


func test_roof_hides_inside_and_behind() -> void:
	var r := IsoTiles.Piece.new()
	r.roof = true
	r.building = "motel"
	r.depth = 200.0
	r.screen_rect = Rect2(0, 0, 100, 100)
	var far := Rect2(-1000, -1000, 1, 1)
	assert_true(IsoTiles.roofs_over([r], 9999.0, far, "motel").has("motel"), "dentro: some")
	assert_true(IsoTiles.roofs_over([r], 100.0, Rect2(10, 10, 20, 20), "").has("motel"), "atrás: some")
	assert_false(IsoTiles.roofs_over([r], 300.0, Rect2(10, 10, 20, 20), "").has("motel"), "na frente: fica")
	assert_false(IsoTiles.roofs_over([r], 100.0, far, "").has("motel"), "longe: fica")
	r.free()


func test_walk_from_road_to_motel_room() -> void:
	# Navegação pelas peças: do início (estrada, perto da picape) até as portas (células do vão,
	# T-079) da recepção do motel e da lanchonete e a placa da trilha, passando pelas portas de 1 célula.
	var m := _map()
	var nav := CampaignWorld.build_fast_nav(m.world_rect, m.solid_rects(), Infected.RADIUS + TestRoom.NAV_MARGIN_PX)
	for goal in [Vector2(35.5, 9.5), Vector2(33.5, 31.5), Vector2(51.5, 19)]:
		var path := nav.path(m.spawn, goal * 16)
		assert_true(path.size() > 0 and path[-1].distance_to(goal * 16) < 1.0, "caminho até %s" % goal)
	# Prédios fechados: o quarto do motel não é alcançável por fora (a porta 11 está trancada).
	var path := nav.path(m.spawn, Vector2(12.5, 8.5) * 16)
	assert_false(path.size() > 0 and path[-1].distance_to(Vector2(12.5, 8.5) * 16) < 1.0, "quarto fechado")
	# Paredes de verdade continuam fechadas: não há linha reta da rua para dentro do quarto.
	assert_false(nav.clear(Vector2(12.5, 12) * 16, Vector2(12.5, 8.5) * 16 + Vector2(16, 0)))


func test_m4_landmarks() -> void:
	var m := _map()
	var found := {}
	for p in m.pieces:
		found[String(p["peca"])] = p["pos"]
	assert_true(found.has("placa_trilha_ashford_x"), "placa da trilha")
	assert_true(found.has("carro_f_x"), "picape do protagonista")
	assert_true(m.spawn.distance_to(found["carro_f_x"] + Vector2(56, 24)) < 10 * 16, "começa perto da picape")
	assert_eq(m.building_at(Vector2(12.5, 8.5) * 16), "motel")
	# T-079: as peças de dentro (T-060) estão nos interiores.
	var inside := {}
	for id in ["lanchonete", "motel"]:
		for p in WorldMap.load_file(WorldMap.path_for(id)).pieces:
			inside[String(p["peca"])] = id
	for n in ["telefone_parede_x", "radio", "prato", "bilhete", "bilhete_balcao", "balcao_recepcao_x", "livro_hospedes"]:
		assert_true(inside.has(n), "peça da T-060 num interior: " + n)
	assert_eq(inside.get("cama_casal_y"), "motel", "quarto do motel com cama")


func test_weighted_floor_is_fixed() -> void:
	var w := [0.8, 0.2]
	assert_eq(WorldMap.weighted(5, 7, 3, w), WorldMap.weighted(5, 7, 3, w))
	var n := 0
	for x in 40:
		for y in 40:
			n += WorldMap.weighted(x, y, 1, w)
	assert_true(n > 150 and n < 500, "uns 20%% na 2ª variação (%d de 1600)" % n)


func test_menu_campaign_available() -> void:
	assert_true(ResourceLoader.exists(MainMenu.SCENE_CAMPAIGN), "botão CAMPANHA abre a cena")


class FakeUi extends Node:
	var reading := false

	func is_reading() -> bool:
		return reading


func _push(ev: InputEvent) -> void:
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _mouse(pressed: bool) -> void:
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = pressed
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	_push(m)


func _touch(pressed: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.pressed = pressed
	_push(t)


## T-092 (J5 do qa-M5): o toque/clique/tecla que fecha a leitura não chega à luta nem a outra
## ação. A sala segue "lendo" até o gesto soltar; a luta do ferido (que espera is_reading) só
## abre depois.
func test_closing_gesture_holds_reading() -> void:
	var world := CampaignWorld.new()
	var ui := FakeUi.new()
	world.ui = ui
	assert_false(world.is_reading())
	# Toque: fecha no aperto; até soltar, ainda lendo.
	ui.reading = true
	assert_true(world.is_reading())
	_touch(true)
	ui.reading = false
	assert_true(world.is_reading(), "toque que fechou ainda na tela")
	_touch(false)
	assert_false(world.is_reading(), "soltou: a partida segue")
	# Clique (PC).
	ui.reading = true
	world.is_reading()
	_mouse(true)
	ui.reading = false
	assert_true(world.is_reading(), "clique que fechou ainda apertado")
	_mouse(false)
	assert_false(world.is_reading())
	# E (interact).
	ui.reading = true
	world.is_reading()
	Input.action_press(&"interact")
	ui.reading = false
	assert_true(world.is_reading(), "E que fechou ainda apertado")
	Input.action_release(&"interact")
	assert_false(world.is_reading())
	# Fechou sem gesto (código) e um clique depois não volta a travar.
	ui.reading = true
	world.is_reading()
	ui.reading = false
	assert_false(world.is_reading(), "sem gesto: segue na hora")
	_mouse(true)
	assert_false(world.is_reading(), "clique novo não é o gesto que fechou")
	_mouse(false)
	ui.free()
	world.free()
