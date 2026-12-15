extends "res://tests/test_case.gd"
## Percurso completo do prólogo (T-063) na CAMPANHA: jogo novo, abertura e fala de início,
## porta-luvas, portas trancadas do motel, lanchonete por dentro (aviso, caixa, bilhete, rádio,
## pratos, telefone, panfleto), motel por dentro (livro de hóspedes, portas trancadas, cama),
## dormir até o meio-dia, sair, a placa da trilha (T-072) e a floresta até a estrada para Ashford (T-086),
## passando pela casa de manutenção (pé de cabra). T-079: os 3 interiores são mapas próprios,
## com a troca de mapa ao pisar na porta. Teleporta o jogador para um ponto livre ao lado de cada
## objeto ou porta, mas confere que dá para chegar lá andando (navegação com o raio do jogador) e
## que o USAR acharia aquele objeto (o mais perto, dentro do alcance).

const TEST_SAVE := "user://test_t063.save"
## Ordem do roteiro 7.1 (noite), por mapa.
const OUTSIDE_NIGHT := ["porta_luvas", "porta_quarto_1", "porta_quarto_2", "porta_quarto_3", "porta_quarto_4",
		"porta_quarto_5", "porta_quarto_6"]
const DINER := ["aviso_agua", "caixa_aberto", "bilhete_caixa", "radio", "pratos", "telefone", "panfleto_halden"]
const MOTEL := ["livro_motel", "porta_interna_2", "porta_interna_4", "porta_interna_6", "cama"]
const FOREST := ["placa_entrada", "marcas_pneu", "equipamentos", "ordem_servico", "cervo", "cerca_halden",
		"placa_halden", "aviso_cerca", "casa_porta", "casa_fundos"]
const DOCS := ["aviso_agua", "bilhete_caixa", "livro_motel", "panfleto_halden"]

var nav: NavGrid


func _run_for(flow: PrologueFlow, seconds: float, dt := 0.05) -> void:
	for i in int(ceil(seconds / dt)):
		flow.tick(dt)


## CAMPANHA fora da árvore (o runner não roda _ready): os passos do _ready um a um; o mapa sai
## da viagem pendente ou do save (sem nenhum: jogo novo no prólogo).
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
	world.update_doc_counter()
	world.start_prologue()
	var m := world.map
	nav = CampaignWorld.build_fast_nav(m.world_rect, m.solid_rects(), Player.RADIUS + 0.5)
	return main


func _free_campaign(main: Node) -> void:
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


## A fonte pixel troca travessões por hífen.
func _plain(lines: Array) -> Array:
	return lines.map(func(l): PrologueFlow.plain(String(l)))


func _by_id(world: CampaignWorld, id: String) -> Interactable:
	for it in world.interactable_list():
		if String(it.id) == id:
			return it
	return null


## O que o USAR acharia com o jogador em pos (mesma regra de TestRoom.interactable_near).
func _near(world: CampaignWorld, pos: Vector2) -> Interactable:
	var best: Interactable = null
	for it: Interactable in world.interactable_list():
		if not it.can_interact():
			continue
		var d := pos.distance_to(it.position)
		if d <= TestRoom.INTERACT_PX and (best == null or d < pos.distance_to(best.position)):
			best = it
	return best


## Ponto livre ao lado do objeto, alcançável andando de from, de onde o USAR acha o objeto.
func _stand_point(world: CampaignWorld, it: Interactable, from: Vector2) -> Vector2:
	for r in [8.0, 10.0, 12.0, 14.0, 16.0, 18.0, 20.0, 22.0]:
		for k in 16:
			var c: Vector2 = it.position + Vector2.from_angle(TAU * k / 16.0) * r
			if nav._blocked(c) or _near(world, c) != it or not world.map.door_at(c).is_empty():
				continue
			var path := nav.path(from, c)
			if path.size() > 0 and path[-1].distance_to(c) < 1.0:
				return c
	return Vector2.INF


## Anda até o objeto (teleporte num ponto alcançável) e usa. Devolve o resultado.
func _visit(world: CampaignWorld, id: String) -> Dictionary:
	var it := _by_id(world, id)
	assert_not_null(it, "interação %s no mapa" % id)
	if it == null:
		return {}
	var pos := _stand_point(world, it, world.player.position)
	assert_true(pos != Vector2.INF, "dá para chegar andando e usar: " + id)
	if pos == Vector2.INF:
		return {}
	world.player.position = pos
	world._process(0.0)
	assert_false(world.is_reading(), "nada na tela ao chegar em " + id)
	assert_eq(_near(world, pos), it, "USAR acha " + id)
	return world.run_interaction(it)


## Usa as interações em ordem e confere o efeito de cada uma (a cama fica com a fala aberta).
func _visit_all(world: CampaignWorld, ids: Array) -> void:
	var inter := world.interactions
	for id: String in ids:
		var r := _visit(world, id)
		if r.is_empty():
			continue
		var it := _by_id(world, id)
		match it.kind:
			&"item":
				assert_eq(_plain(world.ui.reading.lines), _plain(inter.lines(it.line_key)), id)
			&"documento":
				assert_eq(world.ui.reading.mode, ReadingState.Mode.DOCUMENT, id)
				assert_eq(world.ui.reading.doc_id, it.document)
				assert_eq(world.ui.reading.docs_read, inter.docs_read.size())
				assert_eq(world.ui.reading.docs_total, 24)  # T-086: + 3 do posto; T-096: + 6 das ruas; T-134: + 8 do centro
			&"cama":
				assert_eq(r.event, &"sleep")
				assert_eq(_plain(world.ui.reading.lines), _plain(inter.lines("cama")))
			&"forcar":
				assert_eq(r.event, &"force", id)
			_:
				assert_eq(_plain(world.ui.reading.lines), _plain(inter.lines(it.line_key)), id)
		if id != "cama":
			_close(world)


## Anda até a porta que leva a dest (alcançável de onde está), pisa nela (troca ao encostar, com
## fade curto) e abre a cena do outro lado, já clareada. Retorna a cena nova.
func _through_door(main: Node, dest: String) -> Node:
	var world: CampaignWorld = main.get_node("Campaign")
	var door := {}
	for d: Dictionary in world.map.doors:
		if d["destino"] == dest:
			door = d
	assert_false(door.is_empty(), "%s: porta para %s" % [world.map_id(), dest])
	if door.is_empty():
		return main
	var c: Vector2 = (Vector2(door["cell"]) + Vector2(0.5, 0.5)) * 16.0
	var path := nav.path(world.player.position, c)
	assert_true(path.size() > 0 and path[-1].distance_to(c) < 1.0, "%s: chega andando na porta para %s" % [world.map_id(), dest])
	world._process(0.0)  # fora das portas: arma
	world.player.position = c
	world._process(0.0)
	_run_for(world.flow, PrologueFlow.DOOR_FADE_S + 0.1)
	var pending := CampaignWorld.pending.duplicate(true)
	assert_eq(pending.get("mapa"), dest, "atravessou para " + dest)
	assert_eq(SaveState.read_file(TEST_SAVE).get("mapa"), dest, "salvou já em " + dest)
	_free_campaign(main)
	main = _campaign(pending)
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), dest)
	assert_eq(world.flow.fade, PrologueFlow.DOOR_FADE_S, "fade curto da porta")
	_run_for(world.flow, PrologueFlow.DOOR_FADE_S + 0.1)
	_close(world)
	assert_true(world.flow.is_idle())
	assert_true(world.map.door_at(world.player.position).is_empty(), "chega fora da porta")
	return main


func _all_used(world: CampaignWorld) -> void:
	for it: Interactable in world.interactable_list():
		if it.kind != &"trilha":
			assert_true(it.used, "%s: usou %s" % [world.map_id(), it.id])


func test_full_prologue_walk() -> void:
	SaveState.delete_file(TEST_SAVE)
	var main := _campaign()
	var world: CampaignWorld = main.get_node("Campaign")
	var inter := world.interactions
	# Todas as interações vêm dos mapas (cama e trilha inclusive): nada de fallback.
	var all := {}
	for id in ["prologo", "lanchonete", "motel", "floresta", "manutencao"]:
		var m := WorldMap.load_file(WorldMap.path_for(id))
		assert_true(CampaignWorld.missing_interactions(m).is_empty(), id + ": sem cama/trilha de reserva")
		var texts := Interactions.load_file()
		if m.texts != "":
			CampaignWorld.add_texts(texts, CampaignWorld.TEXTS_FMT % m.texts)
		for d in m.interactions:
			all[String(d["id"])] = id
			var kind := String(d.get("tipo", "fala"))
			if kind == "documento":
				assert_true(texts.documents.has(String(d["documento"])), "texto do documento " + String(d["id"]))
			elif kind == "forcar":
				assert_false(texts.lines(String(d["fala_sem"])).is_empty())
			elif kind != "item":
				assert_false(texts.lines(String(d.get("fala", ""))).is_empty(), "fala de " + String(d["id"]))
	for id in OUTSIDE_NIGHT + ["trilha"]:
		assert_eq(all.get(id), "prologo", "interação " + id)
	for id in DINER:
		assert_eq(all.get(id), "lanchonete", "interação " + id)
	for id in MOTEL:
		assert_eq(all.get(id), "motel", "interação " + id)
	for id in ["pe_de_cabra", "anotacao_trabalhador"]:
		assert_eq(all.get(id), "manutencao", "interação " + id)
	# Contador de documentos já com o total.
	assert_eq(world.ui.reading.docs_total, 24, "DOCUMENTOS 0/24 (T-086, T-096, T-134)")
	assert_eq(world.ui.reading.docs_read, 0)

	# Abertura e fala de início.
	assert_eq(world.flow.step, PrologueFlow.Step.OPENING)
	world.flow.skip()
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	assert_true(world.is_reading())
	assert_eq(_plain(world.ui.reading.lines), _plain(inter.lines("inicio")), "fala de início")
	_close(world)
	# Placa da trilha à noite: usável, mas só dá a fala trilha_bloqueada (T-062).
	assert_true(_by_id(world, "trilha").can_interact(), "trilha: usável à noite")

	# Noite: roteiro 7.1. Carro (lanterna) e portas trancadas do motel por fora.
	_visit_all(world, OUTSIDE_NIGHT)
	assert_true(world.player.has_flashlight and world.player.flashlight_on, "lanterna")
	# Lanchonete por dentro e de volta para a frente dela.
	main = _through_door(main, "lanchonete")
	world = main.get_node("Campaign")
	assert_true(world.map.interior)
	assert_eq(world.ambient_name(), "interior_noite")
	_visit_all(world, DINER)
	_all_used(world)
	main = _through_door(main, "prologo")
	world = main.get_node("Campaign")
	assert_true(world.player.position.distance_to(world.map.entry_point("lanchonete")) < 1.0, "na frente da lanchonete")
	assert_true(_by_id(world, "porta_luvas").used, "estado do prólogo")
	_all_used(world)
	# Motel: recepção, corredor e o quarto; dorme.
	main = _through_door(main, "motel")
	world = main.get_node("Campaign")
	inter = world.interactions
	_visit_all(world, MOTEL)
	assert_eq(inter.docs_read.size(), 4, "4 documentos lidos")
	# Dorme: fade, 12H, dia, fala de acordar.
	assert_eq(world.flow.step, PrologueFlow.Step.SLEEP_WAIT)
	_close(world)
	_run_for(world.flow, 0.1 + PrologueFlow.FADE_S + PrologueFlow.NOON_S + PrologueFlow.FADE_S + 0.3)
	assert_eq(world.phase, CampaignWorld.PHASE_DAY)
	assert_eq(world.ambient_name(), "interior_dia")
	assert_eq(_plain(world.ui.reading.lines), _plain(inter.lines("acordar")), "acordar")
	_close(world)
	assert_true(CampaignWorld.has_save(TEST_SAVE), "salvou ao dormir")
	assert_eq(SaveState.read_file(TEST_SAVE).get("mapa"), "motel", "save no motel")
	_all_used(world)
	# Dia: sai do motel; a placa da trilha a nordeste leva à floresta (T-072).
	main = _through_door(main, "prologo")
	world = main.get_node("Campaign")
	assert_eq(world.phase, CampaignWorld.PHASE_DAY, "lá fora de dia")
	assert_true(world.fog.visible, "neblina")
	assert_true(world.return_stack.is_empty(), "pilha vazia lá fora")
	assert_true(_by_id(world, "trilha").can_interact(), "de dia a placa libera")
	var r := _visit(world, "trilha")
	assert_eq(r.get("event"), &"trail")
	assert_eq(_plain(world.ui.reading.lines), _plain(world.interactions.lines("placa_trilha")))
	_close(world)
	_run_for(world.flow, 0.1 + PrologueFlow.FADE_S + 0.2)
	assert_eq(world.flow.step, PrologueFlow.Step.TRAVEL_DARK, "escuro, sem tela de fim")
	var pending := CampaignWorld.pending.duplicate(true)
	assert_eq(pending.get("mapa"), "floresta")
	assert_eq(SaveState.read_file(TEST_SAVE).get("mapa"), "floresta", "salvou já na floresta")
	_all_used(world)
	_free_campaign(main)

	# Floresta (roteiro 7.3): trilha, casa de manutenção por dentro, portões e fim.
	main = _campaign(pending)
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "floresta")
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	_close(world)
	_visit_all(world, FOREST)
	main = _through_door(main, "manutencao")
	world = main.get_node("Campaign")
	_visit_all(world, ["anotacao_trabalhador", "pe_de_cabra"])
	assert_true(Interactions.has_crowbar(world.player), "pegou o pé de cabra")
	_all_used(world)
	main = _through_door(main, "floresta")
	world = main.get_node("Campaign")
	assert_true(Interactions.has_crowbar(world.player), "com o pé de cabra lá fora")
	_visit_all(world, ["portao_cerca"])
	nav = CampaignWorld.build_fast_nav(world.map.world_rect, world.map.solid_rects(), Player.RADIUS + 0.5)
	_visit_all(world, ["portao_captacao"])
	nav = CampaignWorld.build_fast_nav(world.map.world_rect, world.map.solid_rects(), Player.RADIUS + 0.5)
	_visit_all(world, ["portoes_estrada"])
	assert_eq(world.interactions.docs_read.size(), 7, "7 documentos lidos")
	# T-086: a estrada de serviço leva à entrada de Ashford (percurso do posto em test_posto.gd).
	r = _visit(world, "saida_estrada")
	assert_eq(r.get("event"), &"trail")
	_close(world)
	_run_for(world.flow, 0.1 + PrologueFlow.FADE_S + 0.2)
	assert_eq(world.flow.step, PrologueFlow.Step.TRAVEL_DARK, "viagem para Ashford")
	assert_eq(CampaignWorld.pending.get("mapa"), "entrada_ashford")
	_free_campaign(main)
	CampaignWorld.pending = {}
	SaveState.delete_file(TEST_SAVE)


func test_dark_needs_building_night_and_no_flashlight() -> void:
	SaveState.delete_file(TEST_SAVE)
	var main := _campaign()
	var world: CampaignWorld = main.get_node("Campaign")
	world.flow.skip()
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	_close(world)
	assert_false(world.in_dark(), "na estrada: não")
	# Entra na lanchonete (interior, T-079) sem lanterna: escuro, fala uma vez.
	main = _through_door(main, "lanchonete")
	world = main.get_node("Campaign")
	assert_true(world.in_dark(), "lanchonete à noite sem lanterna")
	world._process(0.0)
	assert_eq(_plain(world.ui.reading.lines), _plain(world.interactions.lines("sem_lanterna")), "escuro sem lanterna")
	_close(world)
	world._process(0.0)
	assert_false(world.is_reading(), "não repete")
	world.player.has_flashlight = true
	assert_false(world.in_dark(), "com lanterna: não")
	world.player.has_flashlight = false
	world.set_phase(CampaignWorld.PHASE_DAY)
	assert_false(world.in_dark(), "de dia: não")
	_free_campaign(main)
	CampaignWorld.pending = {}
	SaveState.delete_file(TEST_SAVE)
