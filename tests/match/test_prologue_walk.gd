extends "res://tests/test_case.gd"
## Percurso completo do prólogo (T-063) na CAMPANHA: jogo novo, abertura e fala de início,
## escuro sem lanterna, porta-luvas, lanchonete (aviso, caixa, bilhete, rádio, pratos, telefone,
## panfleto), motel (portas trancadas, livro de hóspedes, cama), dormir até o meio-dia e a placa
## da trilha até o FIM DO PRÓLOGO. Teleporta o jogador para um ponto livre ao lado de cada
## objeto, mas confere que dá para chegar lá andando (navegação com o raio do jogador) e que o
## USAR acharia aquele objeto (o mais perto, dentro do alcance).

const TEST_SAVE := "user://test_t063.save"
## Ordem do roteiro 7.1 (noite).
const NIGHT_ORDER := [
	"porta_luvas", "aviso_agua", "caixa_aberto", "bilhete_caixa", "radio", "pratos", "telefone",
	"panfleto_halden", "porta_quarto_2", "porta_quarto_3", "porta_quarto_4", "porta_quarto_5",
	"porta_quarto_6", "livro_motel", "cama",
]
const DOCS := ["aviso_agua", "bilhete_caixa", "livro_motel", "panfleto_halden"]

var nav: NavGrid


func _run_for(flow: PrologueFlow, seconds: float, dt := 0.05) -> void:
	for i in int(ceil(seconds / dt)):
		flow.tick(dt)


## CAMPANHA fora da árvore (o runner não roda _ready): os passos do _ready um a um.
func _campaign() -> Node:
	var main: Node = load("res://src/core/campanha.tscn").instantiate()
	var world: CampaignWorld = main.get_node("Campaign")
	world.save_path = TEST_SAVE
	world.map = WorldMap.load_file()
	world.add_interactables()
	var p := Player.new()
	p._ready()
	p.setup(CombatData.load_default(), "start_act1")
	CampaignWorld.start_without_items(p)
	p.position = world.map.spawn
	world.player = p
	world.ui = load("res://src/ui/game_ui.tscn").instantiate()
	world.add_fog()
	world.set_phase(CampaignWorld.PHASE_NIGHT)
	world.update_doc_counter()
	world.start_prologue()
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
			if nav._blocked(c) or _near(world, c) != it:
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


func test_full_prologue_walk() -> void:
	SaveState.delete_file(TEST_SAVE)
	var main := _campaign()
	var world: CampaignWorld = main.get_node("Campaign")
	var inter := world.interactions
	var m := world.map
	nav = CampaignWorld.build_fast_nav(m.world_rect, m.solid_rects(), Player.RADIUS + 0.5)
	# Todas as interações vêm do mapa (cama e trilha inclusive): nada de fallback.
	assert_true(CampaignWorld.missing_interactions(m).is_empty(), "cama e trilha em \"interacoes\"")
	var ids := {}
	for d in m.interactions:
		ids[String(d["id"])] = true
		var it := _by_id(world, String(d["id"]))
		var kind := String(d.get("tipo", "fala"))
		if kind == "documento":
			assert_true(inter.documents.has(String(d["documento"])), "texto do documento " + String(d["id"]))
		elif kind != "item":
			assert_false(inter.lines(String(d.get("fala", ""))).is_empty(), "fala de " + String(d["id"]))
		assert_not_null(it, String(d["id"]))
	for id in NIGHT_ORDER + ["trilha"]:
		assert_true(ids.has(id), "interação " + id)
	# Contador de documentos já com o total.
	assert_eq(world.ui.reading.docs_total, 4, "DOCUMENTOS 0/4")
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

	# Entrar no escuro (lanchonete) sem lanterna: fala uma vez.
	var spawn := world.player.position
	world.player.position = Vector2(35, 28) * 16
	assert_true(nav.path(spawn, world.player.position).size() > 0)
	world._process(0.0)
	assert_eq(_plain(world.ui.reading.lines), _plain(inter.lines("sem_lanterna")), "escuro sem lanterna")
	_close(world)
	world._process(0.0)
	assert_false(world.is_reading(), "não repete")
	world.player.position = spawn

	# Noite: roteiro 7.1.
	for id: String in NIGHT_ORDER:
		var r := _visit(world, id)
		if r.is_empty():
			continue
		var it := _by_id(world, id)
		match it.kind:
			&"item":
				assert_true(world.player.has_flashlight and world.player.flashlight_on, "lanterna")
				assert_eq(_plain(world.ui.reading.lines), _plain(inter.lines(it.line_key)))
			&"documento":
				assert_eq(world.ui.reading.mode, ReadingState.Mode.DOCUMENT, id)
				assert_eq(world.ui.reading.doc_id, it.document)
				assert_eq(world.ui.reading.docs_read, inter.docs_read.size())
				assert_eq(world.ui.reading.docs_total, 4)
			&"cama":
				assert_eq(r.event, &"sleep")
				assert_eq(_plain(world.ui.reading.lines), _plain(inter.lines("cama")))
			_:
				assert_eq(_plain(world.ui.reading.lines), _plain(inter.lines(it.line_key)), id)
		if id != "cama":
			_close(world)
	assert_eq(inter.docs_read.size(), 4, "4 documentos lidos")
	# Dorme: fade, 12H, dia, fala de acordar.
	assert_eq(world.flow.step, PrologueFlow.Step.SLEEP_WAIT)
	_close(world)
	_run_for(world.flow, 0.1 + PrologueFlow.FADE_S + PrologueFlow.NOON_S + PrologueFlow.FADE_S + 0.3)
	assert_eq(world.phase, CampaignWorld.PHASE_DAY)
	assert_eq(_plain(world.ui.reading.lines), _plain(inter.lines("acordar")), "acordar")
	_close(world)
	assert_true(CampaignWorld.has_save(TEST_SAVE), "salvou ao dormir")

	# Dia: placa da trilha a nordeste e FIM DO PRÓLOGO.
	world.flow.change_scene = false
	var ended := [0]
	world.flow.prologue_ended.connect(func(): ended[0] += 1)
	assert_true(_by_id(world, "trilha").can_interact(), "de dia a placa libera")
	var r := _visit(world, "trilha")
	assert_eq(r.get("event"), &"trail")
	assert_eq(_plain(world.ui.reading.lines), _plain(inter.lines("placa_trilha")))
	_close(world)
	_run_for(world.flow, 0.1 + PrologueFlow.FADE_S + 0.2)
	assert_eq(world.flow.step, PrologueFlow.Step.END_SCREEN, "FIM DO PRÓLOGO")
	_run_for(world.flow, PrologueFlow.END_AUTO_S + 0.2)
	assert_eq(ended[0], 1, "prólogo terminou")
	assert_false(CampaignWorld.has_save(TEST_SAVE), "save apagado")
	for it: Interactable in world.interactable_list():
		assert_true(it.used, "usou " + String(it.id))
	_free_campaign(main)
	SaveState.delete_file(TEST_SAVE)


func test_dark_needs_building_night_and_no_flashlight() -> void:
	SaveState.delete_file(TEST_SAVE)
	var main := _campaign()
	var world: CampaignWorld = main.get_node("Campaign")
	world.flow.skip()
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	_close(world)
	assert_false(world.in_dark(), "na estrada: não")
	world.player.position = Vector2(12.5, 8) * 16
	assert_true(world.in_dark(), "quarto do motel à noite sem lanterna")
	world.player.has_flashlight = true
	assert_false(world.in_dark(), "com lanterna: não")
	world.player.has_flashlight = false
	world.set_phase(CampaignWorld.PHASE_DAY)
	assert_false(world.in_dark(), "de dia: não")
	_free_campaign(main)
	SaveState.delete_file(TEST_SAVE)
