extends "res://tests/test_case.gd"
## Eventos da floresta (T-073): gatilhos por marco (sons sem origem, deslizamento com
## soterramento, estrada de serviço e fim), uma vez cada, no save do mapa; tremor da IsoCamera.

const TEST_SAVE := "user://test_t073.save"
const FOREST := "res://data/mundo/floresta.json"


## CAMPANHA fora da árvore com os passos do _ready (eventos inclusive), na floresta.
func _campaign() -> Node:
	CampaignWorld.pending = {}
	var main: Node = load("res://src/core/campanha.tscn").instantiate()
	var world: CampaignWorld = main.get_node("Campaign")
	world.save_path = TEST_SAVE
	world.change_scene = false
	world.kit = IsoKit.load_file()
	world.resolve_start()
	world.load_map()
	world.add_interactables()
	world.add_events()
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
	world.flow.change_scene = false
	return main


func _forest_save(extra := {}) -> void:
	var snap := {"version": SaveState.VERSION, "mapa": "floresta", "entrada": "trilha",
			"player": {"pos": [0, 0]}, "world": {"fase": "dia"}}
	snap.merge(extra, true)
	SaveState.write_file(TEST_SAVE, snap)


func _open() -> CampaignWorld:
	var world: CampaignWorld = _campaign().get_node("Campaign")
	for i in 30:
		world.flow.tick(0.05)
	_close(world)
	return world


func _free(world: CampaignWorld) -> void:
	var main := world.get_parent()
	world.player.free()
	world.ui.free()
	main.free()


func _close(world: CampaignWorld) -> void:
	for i in 30:
		if not world.is_reading():
			return
		world.ui.advance_dialogue()


func _line(world: CampaignWorld) -> String:
	return world.ui.reading.current_line() if world.is_reading() else ""


func _mark(world: CampaignWorld, k: String) -> Vector2:
	return ForestEvents.cell_center(world.map, world.map.marks[k])


func _run(world: CampaignWorld, seconds: float, dt := 0.05) -> void:
	for i in int(ceil(seconds / dt)):
		world.events.tick(dt)


func _reaches(nav: NavGrid, from: Vector2, to: Vector2) -> bool:
	if nav._blocked(to):
		return false
	var path := nav.path(from, to)
	return nav.clear(from, to) or (path.size() > 0 and path[-1].distance_to(to) < 1.0)


func test_triggers_from_marks() -> void:
	var forest := WorldMap.load_file(FOREST)
	var ids := {}
	for tr in ForestEvents.triggers_for(forest):
		ids[tr["id"]] = tr
	for k in ["som_1", "som_2", "som_3", "som_4", "deslizamento", "estrada_servico", "fim"]:
		assert_true(ids.has(k), "gatilho " + k)
	assert_eq(ids["som_3"]["line"], "som_mata_3")
	assert_eq(ids["som_3"]["kind"], "sound")
	assert_false(ids.has("deslizamento_soterra"), "área do soterramento não é gatilho")
	assert_true(ForestEvents.triggers_for(WorldMap.load_file(WorldMap.DEFAULT_PATH)).is_empty(), "prólogo sem eventos")
	var inter := Interactions.load_file()
	CampaignWorld.add_texts(inter, CampaignWorld.TEXTS_FMT % "floresta")
	for tr in ids.values():
		assert_false(inter.lines(String(tr["line"])).is_empty(), "fala " + String(tr["line"]))
	assert_false(inter.lines("deslizamento_depois").is_empty())


func test_sound_without_source_once() -> void:
	SaveState.delete_file(TEST_SAVE)
	_forest_save()
	var world := _open()
	assert_not_null(world.events, "floresta tem eventos")
	var pieces := world.map.pieces.size()
	world.player.position = _mark(world, "som_1") + Vector2(10, 0)
	world.events.tick(0.05)
	assert_true(world.events.done.has("som_1"))
	assert_eq(_line(world), world.interactions.lines("som_mata_1")[0])
	var o: Vector2 = world.events.last_sound_origin
	var d := o.distance_to(world.player.position)
	assert_true(d > 9 * 16.0, "origem longe, fora da vista (%.0f px)" % d)
	assert_true(world.map.world_rect.has_point(o))
	assert_eq(world.map.pieces.size(), pieces, "sem fonte visível")
	# Uma vez só.
	_close(world)
	world.events.tick(0.05)
	assert_false(world.is_reading(), "não repete")
	# Não dispara durante fala.
	world.show_line("cervo_morto")
	world.player.position = _mark(world, "som_3")
	world.events.tick(0.05)
	assert_false(world.events.done.has("som_3"), "espera a fala fechar")
	_close(world)
	world.events.tick(0.05)
	assert_true(world.events.done.has("som_3"))
	_free(world)
	SaveState.delete_file(TEST_SAVE)


func test_landslide_buries_trail_and_saves() -> void:
	SaveState.delete_file(TEST_SAVE)
	_forest_save()
	var world := _open()
	var ev := world.events
	var back := _mark(world, "madeireira")
	var slide := _mark(world, "deslizamento")
	var nav := CampaignWorld.build_fast_nav(world.map.world_rect, world.map.solid_rects(), Player.RADIUS + 0.5)
	assert_true(_reaches(nav, slide, back), "antes: a trilha volta")
	world.player.position = slide
	ev.tick(0.05)
	assert_true(ev.done.has("deslizamento"))
	assert_eq(_line(world), world.interactions.lines("deslizamento_antes")[0])
	assert_true(ev.locks_player(), "cena: jogador travado")
	assert_true(ForestEvents.burial_rects(world.map).is_empty(), "ainda não soterrou")
	_close(world)
	_run(world, ForestEvents.SHAKE_S + ForestEvents.FADE_OUT_S * 0.5)
	assert_true(ev.black_alpha() > 0.2 and ev.black_alpha() < 1.0, "fade")
	_run(world, ForestEvents.FADE_OUT_S * 0.5 + 0.1)
	assert_eq(ev.black_alpha(), 1.0)
	var rects := ForestEvents.burial_rects(world.map)
	assert_true(rects.size() >= 3, "soterramento + faixa")
	var soterra := _mark(world, "deslizamento_soterra")
	assert_true(rects[0].has_point(soterra) or rects.any(func(r: Rect2): return r.has_point(soterra)), "sobre a trilha atrás")
	var floor_n := 0
	for f in world.map.floor_cells:
		if f["peca"] == ForestEvents.BURY_FLOOR:
			floor_n += 1
	assert_true(floor_n > 20, "chão soterrado")
	for r in rects:
		assert_false(r.grow(4.0).has_point(world.player.position), "jogador fora do soterramento")
	nav = CampaignWorld.build_fast_nav(world.map.world_rect, world.map.solid_rects(), Player.RADIUS + 0.5)
	assert_true(nav._blocked(soterra), "colisão")
	assert_false(_reaches(nav, slide, back), "não tem volta")
	_run(world, ForestEvents.DARK_S + ForestEvents.FADE_IN_S + 0.1)
	assert_false(ev.locks_player())
	assert_eq(ev.black_alpha(), 0.0)
	assert_eq(_line(world), world.interactions.lines("deslizamento_depois")[0])
	assert_eq(world.player.hp, world.player.max_hp, "sem dano")
	# Save do mapa com o evento.
	var saved := SaveState.read_file(TEST_SAVE)
	assert_eq(saved.get("mapa"), "floresta")
	assert_true((saved["world"]["mapas"]["floresta"]["eventos"] as Array).has("deslizamento"))
	_close(world)
	# Forçar um portão refaz o mapa: o soterramento continua.
	world.interactions.opened.append(&"portao_cerca")
	world.refresh_map()
	assert_eq(ForestEvents.burial_rects(world.map).size(), rects.size(), "soterrado depois de refazer o mapa")
	_free(world)

	# CONTINUAR: abre soterrado e não repete.
	world = _open()
	assert_true(world.events.is_buried(), "continua soterrado")
	assert_eq(ForestEvents.burial_rects(world.map).size(), rects.size())
	world.player.position = _mark(world, "deslizamento")
	world.events.tick(0.05)
	assert_false(world.is_reading(), "não repete")
	assert_false(world.events.locks_player())
	_free(world)
	SaveState.delete_file(TEST_SAVE)


func test_road_then_end() -> void:
	SaveState.delete_file(TEST_SAVE)
	_forest_save()
	var world := _open()
	var ended := [0]
	world.flow.prologue_ended.connect(func(): ended[0] += 1)
	world.player.position = _mark(world, "fim")
	world.events.tick(0.05)
	assert_false(world.events.done.has("fim"), "fim só depois da estrada")
	world.player.position = _mark(world, "estrada_servico")
	world.events.tick(0.05)
	assert_eq(_line(world), world.interactions.lines("estrada_servico")[0])
	_close(world)
	world.player.position = _mark(world, "fim")
	world.events.tick(0.05)
	assert_eq(_line(world), world.interactions.lines("fim_trecho")[0])
	assert_eq(world.flow.step, PrologueFlow.Step.TRAVEL_WAIT, "T-086: viagem, não o fim")
	_close(world)
	for i in int((PrologueFlow.FADE_S + 0.3) / 0.05):
		world.flow.tick(0.05)
	assert_eq(world.flow.step, PrologueFlow.Step.TRAVEL_DARK)
	assert_eq([world.flow.travel_map, world.flow.travel_entry], ["entrada_ashford", "estrada"], "para a entrada de Ashford")
	assert_eq(ended[0], 0)
	CampaignWorld.pending = {}
	_free(world)
	SaveState.delete_file(TEST_SAVE)


func test_camera_shake() -> void:
	var cam := IsoCamera.new()
	cam.shake(1.5, 3.0)
	assert_true(cam.is_shaking())
	var moved := false
	for i in 10:
		cam.update_shake(0.05)
		moved = moved or cam.shake_offset.length() > 0.0
		assert_true(absf(cam.shake_offset.x) <= 3.0 and absf(cam.shake_offset.y) <= 3.0)
	assert_true(moved, "treme")
	cam.update_shake(2.0)
	cam.update_shake(0.05)
	assert_false(cam.is_shaking())
	assert_eq(cam.shake_offset, Vector2.ZERO, "para")
	cam.free()


class FakeRoom extends Node:
	var opened_calls: Array = []

	func open_passage(id: StringName) -> void:
		opened_calls.append(id)


## Item com "abre": ao pegar, o bloqueio abre (save) e a peça do item sai do mapa.
func test_item_removes_its_piece() -> void:
	var it := Interactable.from_dict({"id": "pe_de_cabra", "celula": [52, 20], "tipo": "item",
			"item": "pe_de_cabra", "fala": "pe_de_cabra", "abre": "pe_de_cabra_bancada"}, 16.0)
	var p := Player.new()
	p._ready()
	p.setup(CombatData.load_default(), "start_act1")
	var room := FakeRoom.new()
	p.room = room
	var inter := Interactions.load_file()
	var r := inter.run(it, p)
	assert_true(Interactions.has_crowbar(p))
	assert_eq(r.opens, &"pe_de_cabra_bancada")
	assert_true(inter.is_open(&"pe_de_cabra_bancada"))
	assert_eq(room.opened_calls, [&"pe_de_cabra_bancada"])
	assert_true((inter.state()["opened"] as Array).has("pe_de_cabra_bancada"), "vai no save")
	var objs := [{"peca": "bancada_x", "celula": [51, 19]},
			{"peca": "pe_de_cabra_bancada_x", "celula": [51, 19], "bloqueio": "pe_de_cabra_bancada"}]
	var out := Interactions.open_objects(objs, inter.opened)
	assert_eq(out.size(), 1, "só a bancada fica")
	assert_eq(out[0]["peca"], "bancada_x")
	# Pegar de novo não abre outra vez.
	inter.run(it, p)
	assert_eq(room.opened_calls.size(), 1)
	it.free()
	p.free()
	room.free()
