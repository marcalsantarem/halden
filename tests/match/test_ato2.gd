extends "res://tests/test_case.gd"
## T-136 (decisões 71–73): abertura do Ato II. Save do Ato I com ActEnd.FLAG → manhã na igreja com o
## inventário, o baú e o mundo intactos, falas da manhã (centro_pt_BR.json), save marcado com
## ato2_iniciado; depois CAMPANHA continua do save. Ruas de dia; save sem a marca segue o Ato I.

const TEST_SAVE := "user://test_t136_ato2.save"


func _run_for(flow: PrologueFlow, seconds: float, dt := 0.05) -> void:
	for i in int(ceil(seconds / dt)):
		flow.tick(dt)


## CAMPANHA fora da árvore com os passos do _ready (como em test_igreja.gd).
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
	return main


func _free(main: Node) -> void:
	var world: CampaignWorld = main.get_node("Campaign")
	world.player.free()
	world.ui.free()
	main.free()


func _has(world: CampaignWorld, id: String) -> bool:
	for it in world.interactable_list():
		if String(it.id) == id:
			return true
	return false


## Save do Ato I na igreja (como o do ponto "salvar"), com inventário e baú, e o fim do ato marcado.
func _act1_save(mark := true) -> void:
	SaveState.delete_file(TEST_SAVE)
	var main := _campaign({"version": SaveState.VERSION, "mapa": "igreja", "entrada": "porta", "chegando": true, "player": {"items": {}}})
	var w: CampaignWorld = main.get_node("Campaign")
	assert_eq(w.act, 1)
	w.player.has_flashlight = true
	w.player.mag = 3
	w.player.reserve = 7
	w.player.bandages = 2
	w.player.hp = 4
	w.interactions.chest["balas"] = 5
	w.interactions.docs_read.append(&"bilhete_igreja")
	w.map_states["ruas"] = {"used": ["viatura_balas"], "opened": []}
	assert_true(w.save_game(&"salvar_igreja", true))
	_free(main)
	if mark:
		ActEnd.mark_done(TEST_SAVE)


func test_act2_cell_is_free() -> void:
	var m := WorldMap.load_file(WorldMap.path_for(CampaignWorld.ACT2_MAP), IsoKit.load_file())
	var p := CampaignWorld.ACT2_CELL * m.cell
	assert_true(m.world_rect.has_point(p), "dentro da igreja")
	for r: Rect2 in m.solid_rects():
		assert_false(r.grow(Player.RADIUS).has_point(p), "lugar da manhã livre")


func test_morning_texts_exist() -> void:
	var inter := Interactions.load_file()
	CampaignWorld.add_texts(inter, CampaignWorld.TEXTS_FMT % CampaignWorld.ACT2_TEXTS)
	for k in CampaignWorld.ACT2_LINES.split("+"):
		assert_false(inter.lines(k).is_empty(), "fala " + k)


func test_act1_save_opens_act2_morning() -> void:
	_act1_save()
	var main := _campaign()
	var w: CampaignWorld = main.get_node("Campaign")
	assert_eq(w.act, 2, "Ato II")
	assert_eq(w.map_id(), "igreja", "manhã na igreja")
	assert_eq(w.phase, CampaignWorld.PHASE_DAY, "de dia")
	assert_eq(w.player.position, CampaignWorld.ACT2_CELL * w.map.cell, "junto do banco")
	assert_true(w.player.has_flashlight, "lanterna")
	assert_eq(w.player.mag, 3, "tambor")
	assert_eq(w.player.reserve, 7, "balas")
	assert_eq(w.player.bandages, 2, "curativos")
	assert_eq(w.player.hp, 4, "vida")
	assert_eq(int(w.interactions.chest.get("balas", 0)), 5, "baú")
	assert_true(w.interactions.docs_read.has(&"bilhete_igreja"), "documentos lidos")
	assert_eq(w.map_states.get("ruas", {}).get("used"), ["viatura_balas"], "mundo do Ato I")
	assert_false(_has(w, "dormir_igreja"), "o colchonete do fim do Ato I sai")
	assert_true(_has(w, "salvar_igreja") and _has(w, "bau_igreja"), "igreja continua abrigo")
	var snap := SaveState.read_file(TEST_SAVE)
	assert_true(bool(snap.get(CampaignWorld.ACT2_FLAG, false)), "save marcado ato2_iniciado")
	assert_true(bool(snap.get(ActEnd.FLAG, false)), "marca do Ato I mantida")
	assert_eq(snap.get("mapa"), "igreja")
	assert_eq(int(snap["player"]["reserve"]), 7)
	assert_eq(w.flow.step, PrologueFlow.Step.FADE_IN, "clareia")
	_run_for(w.flow, PrologueFlow.FADE_S + 0.1)
	assert_true(w.is_reading(), "falas da manhã")
	assert_eq(w.ui.reading.lines[0], w.interactions.lines("igreja_manha_1")[0])
	_free(main)

	# CAMPANHA de novo: continua do save, sem refazer a manhã.
	var main2 := _campaign()
	var w2: CampaignWorld = main2.get_node("Campaign")
	assert_eq(w2.act, 2)
	assert_false(w2.act2_opening, "manhã só uma vez")
	assert_eq(w2.player.reserve, 7)
	assert_false(_has(w2, "dormir_igreja"))
	_run_for(w2.flow, PrologueFlow.FADE_S + 0.1)
	assert_false(w2.is_reading(), "sem as falas da manhã")
	_free(main2)
	SaveState.delete_file(TEST_SAVE)


func test_act2_travel_keeps_flags_and_streets_by_day() -> void:
	_act1_save()
	var main := _campaign()
	var w: CampaignWorld = main.get_node("Campaign")
	var snap := w.travel("ruas", "igreja")
	assert_true(bool(snap.get(CampaignWorld.ACT2_FLAG, false)), "viagem leva a marca")
	assert_true(ActEnd.is_done(TEST_SAVE) and bool(SaveState.read_file(TEST_SAVE).get(CampaignWorld.ACT2_FLAG, false)),
			"save da viagem marcado")
	_free(main)
	var main2 := _campaign(snap)
	var r: CampaignWorld = main2.get_node("Campaign")
	assert_eq(r.map_id(), "ruas")
	assert_eq(r.act, 2)
	assert_eq(r.phase, CampaignWorld.PHASE_DAY)
	assert_eq(r.ambient_name(), "dia_neblina", "ruas de dia no Ato II")
	r.player.bandages = 5
	assert_true(r.persist_pickup())
	assert_true(bool(SaveState.read_file(TEST_SAVE).get(CampaignWorld.ACT2_FLAG, false)), "item pego mantém a marca")
	_free(main2)
	SaveState.delete_file(TEST_SAVE)


func test_save_without_flag_stays_act1() -> void:
	_act1_save(false)
	var main := _campaign()
	var w: CampaignWorld = main.get_node("Campaign")
	assert_eq(w.act, 1)
	assert_true(_has(w, "dormir_igreja"), "fim do Ato I continua")
	assert_false(SaveState.read_file(TEST_SAVE).has(CampaignWorld.ACT2_FLAG))
	_free(main)
	var main2 := _campaign({"version": SaveState.VERSION, "mapa": "ruas", "entrada": "igreja", "chegando": true, "player": {"items": {}}})
	var r: CampaignWorld = main2.get_node("Campaign")
	assert_eq(r.ambient_name(), "fim_tarde", "Ato I: fim de tarde")
	_free(main2)
	SaveState.delete_file(TEST_SAVE)


func test_act2_snapshot_from_other_map() -> void:
	var snap := {"version": SaveState.VERSION, "mapa": "ruas", "infected": [{"id": "a"}], "save": {}, "ponto": true,
			"world": {"pilha": [{"mapa": "ruas"}]}, ActEnd.FLAG: true}
	var s := CampaignWorld.act2_snapshot(snap)
	assert_eq(s["mapa"], "igreja")
	assert_false(s.has("infected"), "infectados eram de outro mapa")
	assert_false(s.has("save") or s.has("ponto"))
	assert_eq(s["world"]["pilha"], [])
	assert_eq(snap["mapa"], "ruas", "não muda o original")
