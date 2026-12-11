extends "res://tests/test_case.gd"
## Interiores em mapas próprios (T-077, decisão 44): contrato de "porta"/"entradas" no
## WorldMap, corte das paredes da frente, luz do interior, porta ao encostar com fade curto,
## pilha de retorno, save por mapa e CONTINUAR dentro do interior (mapa `teste_interior`).

const TEST_SAVE := "user://test_t077.save"
const INTERIOR := "res://data/mundo/teste_interior.json"


func _run_for(flow: PrologueFlow, seconds: float, dt := 0.05) -> void:
	for i in int(ceil(seconds / dt)):
		flow.tick(dt)


## CAMPANHA fora da árvore com os passos do _ready (como em test_forest.gd).
func _campaign(pending := {}) -> Node:
	CampaignWorld.pending = pending
	var main: Node = load("res://src/core/campanha.tscn").instantiate()
	var world: CampaignWorld = main.get_node("Campaign")
	world.save_path = TEST_SAVE
	world.change_scene = false
	world.kit = IsoKit.load_file()
	world.resolve_start()
	world.load_map()
	world.add_backdrop()
	world.add_interactables()
	var p := Player.new()
	p._ready()
	p.setup(CombatData.load_default(), "start_act1")
	CampaignWorld.start_without_items(p)
	p.position = world.map.spawn
	p.room = world
	world.player = p
	world.ui = load("res://src/ui/game_ui.tscn").instantiate()
	world.add_fog()
	world.set_phase(StringName(world.map.phase) if world.map.phase != "" else CampaignWorld.PHASE_NIGHT)
	world.start_prologue()
	return main


func _free(main: Node) -> void:
	var world: CampaignWorld = main.get_node("Campaign")
	world.player.free()
	world.ui.free()
	main.free()


func _close(world: CampaignWorld) -> void:
	for i in 30:
		if not world.is_reading():
			return
		if world.ui.reading.mode == ReadingState.Mode.DOCUMENT:
			world.ui.close_document()
		else:
			world.ui.advance_dialogue()


func _by_id(world: CampaignWorld, id: String) -> Interactable:
	for it in world.interactable_list():
		if String(it.id) == id:
			return it
	return null


func _center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * 16.0


func test_interior_map_data() -> void:
	var m := WorldMap.load_file(INTERIOR)
	assert_true(m.errors.is_empty(), "sem erros: %s" % [m.errors])
	assert_eq(m.id, "teste_interior")
	assert_true(m.interior)
	assert_false(m.roof_hides)
	assert_eq(m.light_profiles.get("noite"), "interior_noite")
	var amb: Dictionary = LightConfig.get_default()["ambiente"]
	assert_true(amb.has("interior_noite") and amb.has("interior_dia"), "perfis em luz.json")
	# Porta: fora das interações, em doors.
	assert_eq(m.doors.size(), 1)
	assert_eq(m.doors[0]["destino"], WorldMap.BACK)
	assert_eq(m.doors[0]["cell"], Vector2i(3, 6))
	for d in m.interactions:
		assert_true(String(d.get("tipo", "")) != "porta", "porta não vira Interactable")
	assert_eq(m.door_at(_center(Vector2i(3, 6)))["id"], "saida")
	assert_true(m.door_at(m.entry_point("porta")).is_empty(), "entrada fora da porta")
	# Entradas em lista, com direção.
	assert_eq(m.entry_dir("porta"), WorldMap.DIR_NAMES.find("n"))
	assert_eq(m.entry_dir("nao_existe"), -1)
	# Paredes da frente cortadas: peça _corte do kit ou só colisão.
	var cut := 0
	for p in m.pieces:
		if (p["pos"] as Vector2).y == 7 * 16.0 or (p["pos"] as Vector2).x == 8 * 16.0:
			cut += 1
			assert_true(p["hidden"] or String(p["peca"]).ends_with("_corte"), "cortada: " + String(p["peca"]))
		elif String(p["peca"]).begins_with("parede_"):
			assert_false(p["hidden"], "parede do fundo visível")
	assert_eq(cut, 15, "8 + 7 peças da frente")
	var blocked := false
	for r: Rect2 in m.solid_rects():
		if r.has_point(Vector2(1.5 * 16, 7 * 16 + 1)):
			blocked = true
	assert_true(blocked, "parede cortada continua sólida")
	# T-079: o prólogo tem prédios fechados e as portas para os interiores.
	var prol := WorldMap.load_file(WorldMap.DEFAULT_PATH)
	assert_true(not prol.roof_hides and not prol.interior and prol.doors.size() == 2)


## T-079: os três interiores montados (lanchonete, motel, casa de manutenção) e as portas de fora.
func test_built_interiors() -> void:
	var outside := {"lanchonete": "prologo", "motel": "prologo", "manutencao": "floresta"}
	var kit := IsoKit.load_file()
	for id: String in outside:
		var m := WorldMap.load_file(WorldMap.path_for(id), kit)
		assert_true(m.errors.is_empty(), "%s sem erros: %s" % [id, m.errors])
		assert_true(m.interior and not m.roof_hides, id + ": interior fechado")
		assert_eq(m.light_profiles, {"noite": "interior_noite", "dia": "interior_dia"}, id + ": luz")
		assert_true(m.pieces.size() > 50, id + ": detalhado")
		assert_true(m.decals.size() >= 2, id + ": decalques")
		# Uma porta de saída para fora, na entrada certa do mapa de fora; chega fora dela.
		assert_eq(m.doors.size(), 1, id + ": porta de saída")
		var d: Dictionary = m.doors[0]
		var out := WorldMap.load_file(WorldMap.path_for(outside[id]), kit)
		assert_eq(d["destino"], outside[id])
		assert_true(out.entries.has(d["entrada"]), "%s: entrada %s lá fora" % [id, d["entrada"]])
		assert_true(m.door_at(m.entry_point("porta")).is_empty(), id + ": entrada fora da porta")
		assert_true(out.door_at(out.entry_point(d["entrada"])).is_empty(), id + ": chega fora da porta de fora")
		# A porta de fora leva à entrada "porta" do interior.
		var back := {}
		for od: Dictionary in out.doors:
			if od["destino"] == id:
				back = od
		assert_eq(back.get("entrada"), "porta", id + ": porta de fora")
		# Paredes da frente cortadas (peças _corte_ do kit) e janelas com a fase.
		var cut := 0
		var phases := {}
		for p in m.pieces:
			if String(p["peca"]).contains("_corte_"):
				cut += 1
			if p["fase"] != "":
				phases[p["fase"]] = true
		assert_true(cut > 10, id + ": frente cortada")
		assert_true(phases.has("noite") and phases.has("dia"), id + ": janelas de noite e de dia")
		# Anda da entrada até a porta e até cada interação.
		var nav := CampaignWorld.build_fast_nav(m.world_rect, m.solid_rects(), Player.RADIUS + 0.5)
		var start := m.entry_point("porta")
		var goals: Array = [(Vector2(d["cell"]) + Vector2(0.5, 0.5)) * 16.0]
		for it in m.interactions:
			if not String(it["id"]).begins_with("porta_interna"):
				var c: Array = it["celula"]
				goals.append((Vector2(float(c[0]), float(c[1])) + Vector2(0.5, 0.5)) * 16.0)
		for g: Vector2 in goals:
			var ok := false
			for k in 16:
				var c := g + Vector2.from_angle(TAU * k / 16.0) * (0.0 if k == 0 and g == goals[0] else 14.0)
				var path := nav.path(start, c)
				if not nav._blocked(c) and path.size() > 0 and path[-1].distance_to(c) < 1.0:
					ok = true
					break
			assert_true(ok, "%s: chega andando em %s" % [id, g / 16.0])


## T-079: divisória cheia vista da frente e cortada de dentro dos cômodos de trás; janela por fase.
func test_room_cut_and_phase_windows() -> void:
	var m := WorldMap.load_file(WorldMap.path_for("lanchonete"))
	assert_eq(m.room_at(Vector2(8.5, 15.5) * 16), "salao")
	assert_eq(m.room_at(Vector2(5, 3) * 16), "cozinha")
	var full: Dictionary = {}
	var half: Dictionary = {}
	for p in m.pieces:
		if (p["pos"] as Vector2) == Vector2(3, 7) * 16:
			if (p["hide_in"] as PackedStringArray).has("cozinha"):
				full = p
			elif (p["show_in"] as PackedStringArray).has("cozinha"):
				half = p
	assert_eq(full.get("peca"), "parede_lanchonete_int_lisa_x", "divisória cheia")
	assert_eq(half.get("peca"), "parede_lanchonete_corte_meia_x", "divisória cortada")
	var kit := IsoKit.load_file()
	var a := IsoTiles.make_piece(full, kit)
	var b := IsoTiles.make_piece(half, kit)
	assert_true(a.shown("salao", "noite") and not b.shown("salao", "noite"), "do salão: cheia")
	assert_true(not a.shown("cozinha", "noite") and b.shown("cozinha", "noite"), "da cozinha: cortada")
	a.free()
	b.free()
	var night := IsoTiles.Piece.new()
	night.phase = "noite"
	assert_true(night.shown("", "noite") and night.shown("", "") and not night.shown("", "dia"))
	night.free()
	# IsoTiles aplica ao montar e na troca de fase.
	var tiles := IsoTiles.new()
	var focus := Node2D.new()
	focus.position = Vector2(5, 3) * 16
	tiles.phase = "dia"
	tiles.setup(m, kit, focus)
	var shown := {"cheia": 0, "meia": 0, "noite": 0, "dia": 0}
	for p: IsoTiles.Piece in tiles.pieces:
		if p.visible and not p.show_in.is_empty():
			shown["meia"] += 1
		if p.visible and not p.hide_in.is_empty():
			shown["cheia"] += 1
		if p.visible and p.phase != "":
			shown[p.phase] += 1
	assert_eq(shown["cheia"], 0, "na cozinha, nenhuma peça cheia da divisória")
	assert_true(shown["meia"] > 0)
	assert_true(shown["dia"] > 0 and shown["noite"] == 0, "janelas de dia")
	tiles.set_phase("noite")
	var nights := 0
	for p: IsoTiles.Piece in tiles.pieces:
		if p.visible and p.phase == "dia":
			nights -= 100
		if p.visible and p.phase == "noite":
			nights += 1
	assert_true(nights > 0, "janelas de noite")
	tiles.free()
	focus.free()


func test_roof_option() -> void:
	var p := IsoTiles.Piece.new()
	p.roof = true
	p.building = "motel"
	p.depth = 100.0
	p.screen_rect = Rect2(-50, -50, 100, 100)
	assert_true(IsoTiles.roofs_over([p], 0.0, Rect2(0, 0, 10, 10), "").has("motel"))
	assert_true(IsoTiles.roofs_over([p], 0.0, Rect2(0, 0, 10, 10), "motel", false).is_empty(), "desligado")
	p.free()


func test_flow_door_fade() -> void:
	var flow := PrologueFlow.new()
	flow.start_travel("teste_interior", "porta", PrologueFlow.DOOR_FADE_S)
	_run_for(flow, 0.05)
	assert_eq(flow.step, PrologueFlow.Step.TRAVEL_OUT)
	_run_for(flow, PrologueFlow.DOOR_FADE_S)
	assert_eq(flow.step, PrologueFlow.Step.TRAVEL_DARK, "fade curto")
	flow.step = PrologueFlow.Step.IDLE
	flow.start_fade_in("", PrologueFlow.DOOR_FADE_S)
	_run_for(flow, PrologueFlow.DOOR_FADE_S + 0.05)
	assert_true(flow.is_idle())
	flow.free()


func test_door_round_trip_save_continue() -> void:
	SaveState.delete_file(TEST_SAVE)
	# Prólogo (noite), depois da abertura; porta de teste injetada (o prólogo real ganha as
	# portas na T-079).
	var main := _campaign()
	var world: CampaignWorld = main.get_node("Campaign")
	world.flow.skip()
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	_close(world)
	_by_id(world, "porta_luvas").used = true
	var cell := Vector2i(70, 44)
	world.map.doors.append({"id": "porta_teste", "cell": cell, "rect": Rect2(Vector2(cell) * 16.0, Vector2(16, 16)),
			"destino": "teste_interior", "entrada": "porta", "retorno": ""})
	var front := world.player.position
	assert_false(world.check_doors(), "fora da porta")
	assert_true(world.door_armed)
	world.player.position = _center(cell)
	assert_true(world.check_doors(), "encostou: entra")
	assert_eq(world.return_stack, [{"mapa": "prologo", "entrada": "porta_teste", "pos": SaveState.vec(front)}])
	assert_false(world.check_doors(), "uma vez só")
	_run_for(world.flow, PrologueFlow.DOOR_FADE_S + 0.1)
	assert_eq(world.flow.step, PrologueFlow.Step.TRAVEL_DARK)
	var pending := CampaignWorld.pending.duplicate(true)
	assert_eq(pending.get("mapa"), "teste_interior")
	assert_eq(pending.get("entrada"), "porta")
	assert_true(pending.get("porta", false), "chegada com fade curto")
	var saved := SaveState.read_file(TEST_SAVE)
	assert_eq(saved.get("mapa"), "teste_interior", "save já no interior")
	assert_eq((saved["world"]["pilha"] as Array).size(), 1, "pilha no save")
	_free(main)

	# Interior: na entrada, virado para dentro, luz própria, sem chuva, escuro sem lanterna.
	main = _campaign(pending)
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "teste_interior")
	assert_true(world.player.position.distance_to(world.map.entry_point("porta")) < 1.0, "na entrada")
	assert_eq(world.player.dir8, WorldMap.DIR_NAMES.find("n"))
	assert_eq(world.flow.step, PrologueFlow.Step.FADE_IN)
	assert_eq(world.flow.fade, PrologueFlow.DOOR_FADE_S)
	assert_eq(world.ambient_name(), "interior_noite")
	assert_not_null(world.get_node_or_null(^"Backdrop"), "fundo preto")
	var rain := world.get_node_or_null(^"ScreenFx/Rain")
	if rain:
		assert_false(rain.visible, "sem chuva dentro")
	assert_false(world.fog.visible)
	assert_true(world.in_dark(), "noite sem lanterna: escuro")
	assert_eq(world.return_stack.size(), 1, "pilha restaurada")
	_run_for(world.flow, PrologueFlow.DOOR_FADE_S + 0.1)
	assert_true(world.flow.is_idle())
	# Chegou fora da porta, mas a porta só arma depois de sair dela.
	world.player.position = _center(Vector2i(3, 6))
	assert_false(world.check_doors(), "porta desarmada ao chegar")
	world.player.position = world.map.entry_point("porta")
	world.run_interaction(_by_id(world, "lanterna_teste"))
	_close(world)
	assert_true(world.player.has_flashlight)
	assert_true(world.save_game(), "save dentro do interior")
	_free(main)

	# CONTINUAR: abre no interior, com a interação usada e a pilha.
	main = _campaign()
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "teste_interior", "CONTINUAR no interior")
	assert_true(_by_id(world, "lanterna_teste").used)
	assert_true(world.player.has_flashlight)
	assert_eq(world.return_stack.size(), 1)
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	_close(world)
	# Sai: "voltar" desempilha e volta para a frente da porta do prólogo.
	assert_false(world.check_doors())
	world.player.position = _center(Vector2i(3, 6))
	assert_true(world.check_doors(), "sai pela porta")
	assert_true(world.return_stack.is_empty(), "desempilhou")
	_run_for(world.flow, PrologueFlow.DOOR_FADE_S + 0.1)
	pending = CampaignWorld.pending.duplicate(true)
	assert_eq(pending.get("mapa"), "prologo")
	assert_eq(pending.get("entrada"), "porta_teste")
	saved = SaveState.read_file(TEST_SAVE)
	assert_true((saved["world"]["mapas"]["teste_interior"]["used"] as Array).has("lanterna_teste"), "estado do interior")
	_free(main)

	# De volta ao prólogo: sem entrada "porta_teste" no mapa, fica na frente da porta.
	main = _campaign(pending)
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "prologo")
	assert_true(world.player.position.distance_to(front) < 1.0, "frente da porta")
	assert_true(_by_id(world, "porta_luvas").used, "estado do prólogo")
	assert_eq(world.flow.fade, PrologueFlow.DOOR_FADE_S)
	assert_true(world.return_stack.is_empty())
	assert_false(world.checkpoint.has("volta") or world.checkpoint.has("porta"))
	assert_eq(world.ambient_name(), "noite")
	_free(main)
	SaveState.delete_file(TEST_SAVE)


func test_back_without_stack() -> void:
	SaveState.delete_file(TEST_SAVE)
	SaveState.write_file(TEST_SAVE, {"version": SaveState.VERSION, "mapa": "teste_interior", "entrada": "porta",
			"player": {"pos": [0, 0]}, "world": {"fase": "noite"}})
	var main := _campaign()
	var world: CampaignWorld = main.get_node("Campaign")
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	assert_true(world.use_door(world.map.doors[0]).is_empty(), "voltar sem pilha: nada")
	assert_true(world.flow.is_idle())
	assert_true(CampaignWorld.pending.is_empty())
	_free(main)
	SaveState.delete_file(TEST_SAVE)
