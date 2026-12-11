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
	# Mapas de fora: sem portas, telhado some (padrão).
	var prol := WorldMap.load_file(WorldMap.DEFAULT_PATH)
	assert_true(prol.roof_hides and not prol.interior and prol.doors.is_empty())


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
