extends "res://tests/test_case.gd"
## Troca de mapa e floresta (T-072, decisões 41/42): o mapa `floresta` (entrada, fase, textos,
## marcos, bloqueios), a viagem do PrologueFlow, a viagem prólogo → floresta com o save por mapa
## e CONTINUAR, e o percurso da floresta (pé de cabra, dois portões forçados, estrada de serviço
## e saída para a entrada de Ashford, T-086), conferindo que dá para chegar andando.

const TEST_SAVE := "user://test_t072.save"
const FOREST := "res://data/mundo/floresta.json"


class FakeWorld extends Node:
	var reading := false
	var calls: Array = []

	func is_reading() -> bool:
		return reading

	func travel(map_id: String, entry: String) -> Dictionary:
		calls.append("viagem:%s:%s" % [map_id, entry])
		return {}


func _run_for(flow: PrologueFlow, seconds: float, dt := 0.05) -> void:
	for i in int(ceil(seconds / dt)):
		flow.tick(dt)


## CAMPANHA fora da árvore com os passos do _ready (resolve o mapa pelo pending/save).
func _campaign(pending := {}) -> Node:
	CampaignWorld.pending = pending
	var main: Node = load("res://src/core/campanha.tscn").instantiate()
	var world: CampaignWorld = main.get_node("Campaign")
	world.save_path = TEST_SAVE
	world.change_scene = false
	world.kit = IsoKit.load_file()
	world.resolve_start()
	world.load_map()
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


func _nav(world: CampaignWorld) -> NavGrid:
	return CampaignWorld.build_fast_nav(world.map.world_rect, world.map.solid_rects(), Player.RADIUS + 0.5)


func _reaches(nav: NavGrid, from: Vector2, to: Vector2) -> bool:
	if nav._blocked(to):
		return false
	var path := nav.path(from, to)
	return nav.clear(from, to) or (path.size() > 0 and path[-1].distance_to(to) < 1.0)


## Ponto livre ao lado do objeto, alcançável de from, de onde o USAR acha o objeto.
func _stand_point(world: CampaignWorld, nav: NavGrid, it: Interactable, from: Vector2) -> Vector2:
	for r in [8.0, 10.0, 12.0, 14.0, 16.0, 18.0, 20.0, 22.0]:
		for k in 16:
			var c: Vector2 = it.position + Vector2.from_angle(TAU * k / 16.0) * r
			if _reaches(nav, from, c):
				return c
	return Vector2.INF


func _visit(world: CampaignWorld, nav: NavGrid, id: String) -> Dictionary:
	var it := _by_id(world, id)
	assert_not_null(it, "interação " + id)
	if it == null:
		return {}
	var pos := _stand_point(world, nav, it, world.player.position)
	assert_true(pos != Vector2.INF, "dá para chegar andando: " + id)
	if pos == Vector2.INF:
		return {}
	world.player.position = pos
	var r := world.run_interaction(it)
	_close(world)
	return r


## Anda até a porta que leva a dest (alcançável), pisa nela e abre a cena do outro lado
## (já clareada). Retorna a cena nova.
func _through_door(main: Node, nav: NavGrid, dest: String) -> Node:
	var world: CampaignWorld = main.get_node("Campaign")
	var door := {}
	for d: Dictionary in world.map.doors:
		if d["destino"] == dest:
			door = d
	assert_false(door.is_empty(), "porta para " + dest)
	var c: Vector2 = (Vector2(door.get("cell", Vector2i.ZERO)) + Vector2(0.5, 0.5)) * 16.0
	assert_true(_reaches(nav, world.player.position, c), "chega andando na porta para " + dest)
	world._process(0.0)  # fora das portas: arma
	world.player.position = c
	world._process(0.0)
	_run_for(world.flow, PrologueFlow.DOOR_FADE_S + 0.1)
	var pending := CampaignWorld.pending.duplicate(true)
	assert_eq(pending.get("mapa"), dest, "atravessou para " + dest)
	_free(main)
	main = _campaign(pending)
	world = main.get_node("Campaign")
	_run_for(world.flow, PrologueFlow.DOOR_FADE_S + 0.1)
	_close(world)
	return main


func test_forest_map_data() -> void:
	var m := WorldMap.load_file(FOREST)
	assert_true(m.errors.is_empty(), "sem erros: %s" % [m.errors])
	assert_eq(m.id, "floresta")
	assert_eq(WorldMap.path_for("floresta"), FOREST)
	assert_eq(m.phase, "dia", "dia nublado")
	assert_eq(m.texts, "floresta")
	assert_true(m.lights.is_empty(), "de dia, sem luzes de cenário")
	assert_true(m.world_rect.size.x >= 80 * 16 and m.world_rect.size.y >= 60 * 16, "mapa grande")
	assert_true(m.pieces.size() > 800, "mata densa")
	assert_true(m.entries.has("trilha"))
	assert_eq(m.entry_line("trilha"), "entrar_trilha")
	assert_true(m.world_rect.has_point(m.entry_point("trilha")))
	assert_eq(m.entry_point("nao_existe"), m.spawn)
	for k in ["deslizamento", "cervo", "madeireira", "casa_manutencao", "estrada_servico", "fim"]:
		assert_true(m.marks.has(k), "marco " + k)
	# Textos: falas e documentos do mapa vêm de floresta_pt_BR.json.
	var inter := Interactions.load_file()
	CampaignWorld.add_texts(inter, CampaignWorld.TEXTS_FMT % m.texts)
	assert_false(inter.lines("cervo_morto").is_empty())
	assert_false(inter.lines("inicio").is_empty(), "os do prólogo continuam")
	var kinds := {}
	for d in m.interactions:
		var kind := String(d.get("tipo", "fala"))
		kinds[kind] = int(kinds.get(kind, 0)) + 1
		if kind == "documento":
			assert_true(inter.documents.has(String(d["documento"])), "documento " + String(d["id"]))
		elif kind == "forcar":
			assert_false(inter.lines(String(d["fala_sem"])).is_empty())
			assert_false(inter.lines(String(d["fala"])).is_empty())
		else:
			assert_false(inter.lines(String(d.get("fala", ""))).is_empty(), "fala de " + String(d["id"]))
	assert_eq(kinds.get("forcar"), 2, "duas passagens forçáveis")
	assert_eq(kinds.get("item"), null, "pé de cabra: no interior (T-079)")
	assert_eq(m.doors.size(), 1, "porta da casa de manutenção")
	assert_eq(m.doors[0]["destino"], "manutencao")
	assert_false(m.roof_hides, "casa fechada por fora")
	var house := WorldMap.load_file(WorldMap.path_for("manutencao"))
	var items := 0
	for d in house.interactions:
		items += 1 if String(d.get("tipo", "")) == "item" else 0
	assert_eq(items, 1, "pé de cabra na casa")
	assert_eq(kinds.get("trilha"), 1, "saída: estrada para Ashford (T-086)")
	# Bloqueios abertos viram a peça aberta (T-076: portão de tela aberto, não sólido).
	var open := WorldMap.load_file(FOREST, null, ["portao_cerca", "portao_captacao"])
	assert_eq(open.pieces.size(), m.pieces.size(), "portão trocado, não removido")
	var gates := {}
	for p in open.pieces:
		if String(p["peca"]).begins_with("portao_tela"):
			gates[String(p["peca"])] = int(gates.get(String(p["peca"]), 0)) + 1
			assert_false(p["solid"], "portão aberto não é sólido")
	assert_eq(gates, {"portao_tela_aberto_x": 1, "portao_tela_aberto_y": 1})
	for p in m.pieces:
		if String(p["peca"]).begins_with("portao_tela"):
			assert_true(p["solid"], "portão fechado é sólido")


func test_flow_travel_steps() -> void:
	var w := FakeWorld.new()
	var flow := PrologueFlow.new()
	flow.world = w
	w.reading = true
	flow.start_travel("floresta", "trilha")
	_run_for(flow, 1.0)
	assert_eq(flow.step, PrologueFlow.Step.TRAVEL_WAIT, "espera a fala")
	assert_false(flow.eats_input())
	w.reading = false
	_run_for(flow, PrologueFlow.FADE_S * 0.5)
	assert_true(flow.black_alpha() > 0.2 and flow.black_alpha() < 1.0, "escurecendo")
	assert_true(w.calls.is_empty())
	_run_for(flow, PrologueFlow.FADE_S * 0.5 + 0.2)
	assert_eq(flow.step, PrologueFlow.Step.TRAVEL_DARK)
	assert_eq(flow.black_alpha(), 1.0, "fica no escuro até a cena nova")
	assert_true(flow.eats_input() and flow.locks_player())
	assert_eq(w.calls, ["viagem:floresta:trilha"])
	_run_for(flow, 3.0)
	assert_eq(w.calls.size(), 1, "uma vez só")
	flow.free()
	w.free()


func test_travel_prologue_to_forest_and_continue() -> void:
	SaveState.delete_file(TEST_SAVE)
	# Prólogo de dia (save de dormir), com um documento lido e a lanterna.
	var main := _campaign()
	var world: CampaignWorld = main.get_node("Campaign")
	assert_eq(world.map_id(), "prologo")
	world.flow.skip()
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	_close(world)
	world.player.has_flashlight = true
	world.interactions.mark_read(&"aviso_agua")
	_by_id(world, "porta_luvas").used = true
	world.set_phase(CampaignWorld.PHASE_DAY)
	var r := world.run_interaction(_by_id(world, "trilha"))
	assert_eq(r.event, &"trail")
	assert_eq(world.trail_target, {"destino": "floresta", "entrada": "trilha"})
	assert_eq(world.flow.step, PrologueFlow.Step.TRAVEL_WAIT)
	_close(world)
	_run_for(world.flow, PrologueFlow.FADE_S + 0.2)
	assert_eq(world.flow.step, PrologueFlow.Step.TRAVEL_DARK, "sem tela de fim")
	var pending := CampaignWorld.pending.duplicate(true)
	assert_eq(pending.get("mapa"), "floresta")
	assert_eq(pending.get("entrada"), "trilha")
	var saved := SaveState.read_file(TEST_SAVE)
	assert_eq(saved.get("mapa"), "floresta", "save já no mapa novo")
	var prol: Dictionary = saved["world"]["mapas"]["prologo"]
	assert_true((prol["used"] as Array).has("porta_luvas") and (prol["used"] as Array).has("trilha"), "estado do prólogo")
	_free(main)

	# Cena nova (pending): floresta, na entrada, de dia, clareando com a fala de chegada.
	main = _campaign(pending)
	world = main.get_node("Campaign")
	assert_true(CampaignWorld.pending.is_empty(), "pending consumido")
	assert_eq(world.map_id(), "floresta")
	assert_eq(world.map_path, FOREST)
	assert_true(world.player.position.distance_to(world.map.entry_point("trilha")) < 1.0, "na entrada")
	assert_eq(world.phase, CampaignWorld.PHASE_DAY)
	assert_true(world.fog.visible, "neblina")
	assert_true(world.player.has_flashlight, "itens seguem")
	assert_true(world.interactions.docs_read.has(&"aviso_agua"), "documentos seguem")
	assert_false(world.interactions.lines("cervo_morto").is_empty(), "textos da floresta")
	for it in world.interactable_list():
		assert_false(it.used, "interações da floresta novas: " + String(it.id))
	assert_eq(world.flow.step, PrologueFlow.Step.FADE_IN)
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	assert_true(world.is_reading(), "fala ao entrar na trilha")
	_close(world)
	# Checkpoint de morte: na entrada, não na posição do prólogo.
	assert_true(SaveState.to_vec(world.checkpoint["player"]["pos"]).distance_to(world.map.entry_point("trilha")) < 1.0)
	assert_false(world.checkpoint.has("entrada"))
	# Estado do prólogo continua guardado no mundo.
	var ws := world.world_state()
	assert_true(ws["mapas"].has("prologo") and ws["mapas"].has("floresta"))
	_free(main)

	# CONTINUAR (só o save): abre na floresta, na entrada, sem fala.
	main = _campaign()
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "floresta", "CONTINUAR no mapa certo")
	assert_true(world.player.position.distance_to(world.map.entry_point("trilha")) < 1.0)
	assert_eq(world.flow.step, PrologueFlow.Step.FADE_IN)
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	assert_false(world.is_reading(), "continuar não repete fala")
	_free(main)
	SaveState.delete_file(TEST_SAVE)


func test_old_save_opens_prologue() -> void:
	SaveState.delete_file(TEST_SAVE)
	SaveState.write_file(TEST_SAVE, {"version": SaveState.VERSION, "player": {"pos": [800, 600]},
			"world": {"fase": "dia", "used": ["porta_luvas"], "docs_read": []}})
	var main := _campaign()
	var world: CampaignWorld = main.get_node("Campaign")
	assert_eq(world.map_id(), "prologo", "save sem mapa: prólogo")
	assert_true(_by_id(world, "porta_luvas").used)
	assert_eq(world.phase, CampaignWorld.PHASE_DAY)
	_free(main)
	SaveState.delete_file(TEST_SAVE)


func test_forest_walk_crowbar_gates_and_end() -> void:
	SaveState.delete_file(TEST_SAVE)
	SaveState.write_file(TEST_SAVE, {"version": SaveState.VERSION, "mapa": "floresta", "entrada": "trilha",
			"player": {"pos": [0, 0]}, "world": {"fase": "dia"}})
	var main := _campaign()
	var world: CampaignWorld = main.get_node("Campaign")
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	_close(world)
	var nav := _nav(world)
	var entry := world.player.position
	var road: Vector2 = (Vector2(world.map.marks["estrada_servico"]) + Vector2(0.5, 0.5)) * 16
	var beyond_fence: Vector2 = (Vector2(world.map.marks["cerca_halden"]) + Vector2(-2.5, 0.5)) * 16
	assert_false(_reaches(nav, entry, beyond_fence), "cerca da Halden fecha a passagem")
	assert_false(_reaches(nav, entry, road), "sem forçar não chega à estrada")

	# Na ordem do roteiro 7.3.
	for id in ["placa_entrada", "marcas_pneu", "equipamentos", "ordem_servico", "cervo", "cerca_halden", "placa_halden", "aviso_cerca"]:
		_visit(world, nav, id)
	var r := _visit(world, nav, "portao_cerca")
	assert_eq(r.get("event"), &"", "sem pé de cabra: não abre")
	assert_false(_by_id(world, "portao_cerca").used)
	_visit(world, nav, "casa_porta")
	_visit(world, nav, "casa_fundos")
	# T-079: entra na casa pela porta dos fundos, pega o pé de cabra e volta.
	main = _through_door(main, nav, "manutencao")
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "manutencao")
	var house_nav := _nav(world)
	_visit(world, house_nav, "anotacao_trabalhador")
	_visit(world, house_nav, "pe_de_cabra")
	assert_true(Interactions.has_crowbar(world.player), "pegou o pé de cabra")
	main = _through_door(main, house_nav, "floresta")
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "floresta")
	assert_true(Interactions.has_crowbar(world.player), "com o pé de cabra lá fora")
	assert_true(world.player.position.distance_to(world.map.entry_point("manutencao")) < 1.0, "na frente da casa")
	nav = _nav(world)
	var rects_before := world.map.solid_rects().size()
	r = _visit(world, nav, "portao_cerca")
	assert_eq(r.get("event"), &"force")
	assert_true(world.interactions.is_open(&"portao_cerca"))
	assert_true(world.map.solid_rects().size() <= rects_before, "mapa refeito")
	assert_true(world.map.opened.has(&"portao_cerca"))
	nav = _nav(world)
	assert_true(_reaches(nav, world.player.position, beyond_fence), "portão aberto")
	assert_false(_reaches(nav, world.player.position, road), "falta o portão da captação")
	r = _visit(world, nav, "portao_captacao")
	assert_eq(r.get("event"), &"force")
	nav = _nav(world)
	assert_true(_reaches(nav, world.player.position, road), "chega à estrada de serviço")
	_visit(world, nav, "portoes_estrada")
	assert_eq(world.interactions.docs_read.size(), 3, "3 documentos da floresta")

	# Save com as passagens abertas: recarrega o mapa aberto.
	var snap := SaveState.capture(world, &"teste")
	snap["mapa"] = world.map_id()
	var op: Array = snap["world"]["mapas"]["floresta"]["opened"]
	assert_true(op.has("portao_cerca") and op.has("portao_captacao"), "dois portões abertos no save")
	SaveState.write_file(TEST_SAVE, snap)
	var pos := world.player.position
	_free(main)
	main = _campaign()
	world = main.get_node("Campaign")
	assert_true(world.map.opened.has(&"portao_cerca") and world.map.opened.has(&"portao_captacao"), "passagens abertas ao continuar")
	assert_true(world.player.position.distance_to(pos) < 1.0)
	assert_true(Interactions.has_crowbar(world.player))
	assert_false(_by_id(world, "portao_cerca").can_interact(), "portão já forçado")
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	nav = _nav(world)

	# Saída pela estrada: T-086, leva à entrada de Ashford (o fim provisório passou para o posto).
	r = _visit(world, nav, "saida_estrada")
	assert_eq(r.get("event"), &"trail")
	assert_eq(world.trail_target, {"destino": "entrada_ashford", "entrada": "estrada"})
	_run_for(world.flow, 0.1 + PrologueFlow.FADE_S + 0.2)
	assert_eq(world.flow.step, PrologueFlow.Step.TRAVEL_DARK, "viagem para Ashford")
	assert_eq(CampaignWorld.pending.get("mapa"), "entrada_ashford")
	assert_eq(SaveState.read_file(TEST_SAVE).get("mapa"), "entrada_ashford", "save na entrada")
	CampaignWorld.pending = {}
	_free(main)
	SaveState.delete_file(TEST_SAVE)
