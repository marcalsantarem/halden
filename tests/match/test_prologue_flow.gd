extends "res://tests/test_case.gd"
## Abertura, dormir e fim do prólogo (T-062): efeito de cama/trilha por fase, perfil de luz do
## dia, save em arquivo, máquina de passos do PrologueFlow e a CAMPANHA inteira (jogo novo →
## dormir → continuar de dia).

const TEST_SAVE := "user://test_t062.save"


## Sala dublê do fluxo: registra as chamadas.
class FakeWorld extends Node:
	var reading := false
	var calls: Array = []
	var save_path := TEST_SAVE

	func is_reading() -> bool:
		return reading

	func show_line(key: String) -> void:
		calls.append("fala:" + key)

	func set_phase(p: StringName) -> void:
		calls.append("fase:" + String(p))

	func save_game() -> bool:
		calls.append("save")
		return true


class PhaseRoom extends Node:
	var night := true


func _item(d: Dictionary) -> Interactable:
	return Interactable.from_dict(d)


func _run_for(flow: PrologueFlow, seconds: float, dt := 0.05) -> void:
	var n := int(ceil(seconds / dt))
	for i in n:
		flow.tick(dt)


func test_bed_and_trail_by_phase() -> void:
	var inter := Interactions.load_file()
	var bed := _item({"id": "cama", "tipo": "cama", "fala": "cama", "so_noite": true})
	var trail := _item({"id": "trilha", "tipo": "trilha", "fala": "placa_trilha"})
	var r := inter.run(bed, null)
	assert_eq(r.event, &"sleep")
	assert_eq(r.lines, inter.lines("cama"))
	r = inter.run(trail, null)
	assert_eq(r.event, &"", "trilha à noite não termina")
	assert_eq(r.lines, inter.lines("trilha_bloqueada"))
	inter.night = false
	r = inter.run(trail, null)
	assert_eq(r.event, &"trail")
	assert_eq(r.lines, inter.lines("placa_trilha"))
	assert_false((r.lines as Array).is_empty())
	r = inter.run(bed, null)
	assert_eq(r.event, &"", "de dia a cama não dorme")
	# so_noite
	var room := PhaseRoom.new()
	bed.room = room
	assert_true(bed.can_interact())
	room.night = false
	assert_false(bed.can_interact(), "cama só à noite")
	for n in [bed, trail, room]:
		n.free()


func test_day_fog_light_profile() -> void:
	var cfg := LightConfig.get_default()
	var day := LightConfig.ambient_profile(cfg, "dia_neblina")
	var night := LightConfig.ambient_profile(cfg, "noite")
	assert_true(day.v > night.v + 0.2, "dia bem mais claro que a noite")
	assert_true(absf(day.r - day.b) < 0.1, "nublado: quase cinza")
	assert_eq(LightConfig.ambient_profile(cfg, "nao_existe"), night, "perfil ausente: noite")
	var fog: Dictionary = cfg["neblina"]
	assert_true(float(fog["alfa"]) < 0.25, "neblina leve")
	var bands := Fog.bands(Vector2(384, 216), int(fog["faixas"]), 3.0, float(fog["velocidade_px"]))
	assert_eq(bands.size(), int(fog["faixas"]))


func test_save_file_round_trip() -> void:
	SaveState.delete_file(TEST_SAVE)
	assert_true(SaveState.read_file(TEST_SAVE).is_empty(), "sem arquivo: vazio")
	var snap := {"version": SaveState.VERSION, "world": {"fase": "dia"}, "player": {"pos": [1.5, 2.0]}}
	assert_true(SaveState.write_file(TEST_SAVE, snap))
	var back := SaveState.read_file(TEST_SAVE)
	assert_eq(back["world"]["fase"], "dia")
	assert_eq(SaveState.to_vec(back["player"]["pos"]), Vector2(1.5, 2.0))
	SaveState.write_file(TEST_SAVE, {"version": SaveState.VERSION + 1})
	assert_true(SaveState.read_file(TEST_SAVE).is_empty(), "outra versão: ignora")
	SaveState.delete_file(TEST_SAVE)
	assert_false(FileAccess.file_exists(TEST_SAVE))


func test_opening_then_first_line() -> void:
	var w := FakeWorld.new()
	var flow := PrologueFlow.new()
	flow.world = w
	assert_eq(flow.opening_lines.size(), 3, "linhas da abertura")
	assert_true(flow.hour_text.begins_with("3H"))
	assert_eq(PrologueFlow.plain(flow.hour_text).find("—"), -1, "sem travessão na fonte pixel")
	flow.start_opening()
	assert_true(flow.locks_player() and flow.eats_input())
	assert_eq(flow.black_alpha(), 1.0)
	assert_eq(flow.opening_text_alpha(0), 0.0, "1ª linha ainda não")
	_run_for(flow, PrologueFlow.FIRST_LINE_S + PrologueFlow.LINE_IN_S + 0.1)
	assert_eq(flow.opening_text_alpha(0), 1.0, "1ª linha entrou")
	assert_eq(flow.opening_text_alpha(2), 0.0, "3ª ainda não")
	_run_for(flow, flow.opening_length() - flow.t + 0.1)
	assert_eq(flow.step, PrologueFlow.Step.OPENING_OUT, "clareando")
	assert_true(flow.black_alpha() < 1.0)
	_run_for(flow, PrologueFlow.FADE_S + 0.1)
	assert_true(flow.is_idle())
	assert_eq(w.calls, ["fala:inicio"], "fala de início depois da abertura")
	assert_false(flow.locks_player())
	flow.free()
	w.free()


func test_opening_skip() -> void:
	var w := FakeWorld.new()
	var flow := PrologueFlow.new()
	flow.world = w
	flow.start_opening()
	flow.tick(0.3)
	flow.skip()
	assert_eq(flow.step, PrologueFlow.Step.OPENING_OUT, "clique pula para o clareamento")
	_run_for(flow, PrologueFlow.FADE_S + 0.1)
	assert_eq(w.calls, ["fala:inicio"])
	var key := InputEventKey.new()
	key.keycode = KEY_E
	key.pressed = true
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	assert_true(PrologueFlow._is_skip(touch), "toque pula")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	assert_true(PrologueFlow._is_skip(click), "clique pula")
	flow.free()
	w.free()


func test_sleep_fade_noon_and_wake() -> void:
	var w := FakeWorld.new()
	var flow := PrologueFlow.new()
	flow.world = w
	w.reading = true  # fala "cama" na tela
	flow.start_sleep()
	_run_for(flow, 2.0)
	assert_eq(flow.step, PrologueFlow.Step.SLEEP_WAIT, "espera a fala fechar")
	assert_false(flow.eats_input(), "a fala trata a entrada")
	assert_eq(flow.black_alpha(), 0.0)
	w.reading = false
	flow.tick(0.05)
	assert_eq(flow.step, PrologueFlow.Step.SLEEP_OUT)
	_run_for(flow, PrologueFlow.FADE_S * 0.5)
	assert_true(flow.black_alpha() > 0.3 and flow.black_alpha() < 1.0, "escurecendo")
	assert_true(w.calls.is_empty(), "ainda nada")
	_run_for(flow, PrologueFlow.FADE_S * 0.5 + 0.1)
	assert_eq(flow.step, PrologueFlow.Step.NOON)
	assert_eq(w.calls, ["fase:dia", "save"], "vira dia no escuro e salva já de dia")
	assert_eq(flow.black_alpha(), 1.0)
	_run_for(flow, PrologueFlow.NOON_S * 0.5)
	assert_eq(flow.noon_alpha(), 1.0, "12H na tela")
	_run_for(flow, PrologueFlow.NOON_S * 0.5 + 0.1)
	assert_eq(flow.step, PrologueFlow.Step.FADE_IN)
	_run_for(flow, PrologueFlow.FADE_S + 0.1)
	assert_true(flow.is_idle())
	assert_eq(w.calls, ["fase:dia", "save", "fala:acordar"])
	flow.free()
	w.free()


## T-112: o fim marca o Ato I no save, sem apagar o resto.
func test_trail_end_screen_keeps_save() -> void:
	var w := FakeWorld.new()
	var flow := PrologueFlow.new()
	flow.world = w
	flow.change_scene = false
	SaveState.write_file(TEST_SAVE, {"version": SaveState.VERSION, "mapa": "igreja"})
	var ended := [0]
	flow.prologue_ended.connect(func(): ended[0] += 1)
	flow.start_end()
	_run_for(flow, PrologueFlow.FADE_S + 0.2)
	assert_eq(flow.step, PrologueFlow.Step.END_SCREEN, "FIM DO PRÓLOGO")
	flow.skip()
	assert_eq(ended[0], 0, "clique logo no começo não fecha")
	_run_for(flow, PrologueFlow.END_MIN_S)
	flow.skip()
	assert_eq(ended[0], 1, "fecha e volta ao menu")
	assert_true(flow.is_idle())
	var snap := SaveState.read_file(TEST_SAVE)
	assert_eq(snap.get("mapa"), "igreja", "save mantido no fim")
	assert_true(ActEnd.is_done(TEST_SAVE), "Ato I marcado")
	# Sozinho, depois de END_AUTO_S.
	flow.start_end()
	_run_for(flow, PrologueFlow.FADE_S + PrologueFlow.END_AUTO_S + 0.3)
	assert_eq(ended[0], 2)
	flow.free()
	w.free()


## CAMPANHA fora da árvore (o runner não roda _ready): os passos do _ready um a um.
## CAMPANHA fora da árvore com os passos do _ready; o mapa sai da viagem pendente ou do save
## (T-079: a cama está no motel.json).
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


func _free_campaign(main: Node) -> void:
	var world: CampaignWorld = main.get_node("Campaign")
	world.player.free()
	world.ui.free()
	main.free()


func _close_dialogue(world: CampaignWorld) -> void:
	for i in 8:
		if world.is_reading():
			world.ui.advance_dialogue()


func _find(world: CampaignWorld, kind: StringName) -> Interactable:
	for it in world.interactable_list():
		if it.kind == kind:
			return it
	return null


func test_campaign_new_sleep_continue() -> void:
	SaveState.delete_file(TEST_SAVE)
	var main := _campaign()
	var world: CampaignWorld = main.get_node("Campaign")
	# Jogo novo: noite, chuva, abertura.
	assert_eq(world.map_id(), "prologo")
	assert_eq(world.phase, CampaignWorld.PHASE_NIGHT)
	assert_true(world.night and world.get_node("ScreenFx/Rain").visible)
	assert_false(world.fog.visible, "sem neblina à noite")
	assert_eq(world.flow.step, PrologueFlow.Step.OPENING, "abertura no jogo novo")
	world._process(0.0)
	assert_true(world.player.locked, "parado na abertura")
	world.flow.skip()
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	assert_true(world.is_reading(), "fala de início na caixa")
	_close_dialogue(world)
	assert_false(world.is_reading())
	world._process(0.0)
	assert_false(world.player.locked)
	# Trilha no prólogo; a cama foi para o motel (T-079): nada de cama de reserva aqui.
	var trail := _find(world, &"trilha")
	assert_not_null(trail)
	assert_true(_find(world, &"cama") == null, "cama só no interior do motel")
	if trail == null:
		_free_campaign(main)
		return
	var r := world.run_interaction(trail)
	assert_eq(r.event, &"", "trilha à noite: bloqueada")
	assert_eq(world.flow.step, PrologueFlow.Step.IDLE)
	_close_dialogue(world)
	_free_campaign(main)

	# Dentro do motel (chegando pela porta), com a lanterna: dorme.
	main = _campaign({"version": SaveState.VERSION, "mapa": "motel", "entrada": "porta",
			"player": {"pos": [0, 0], "has_flashlight": true, "flashlight_on": true},
			"world": {"fase": "noite", "pilha": [{"mapa": "prologo", "entrada": "porta_motel", "pos": [568, 184]}]}})
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "motel")
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	_close_dialogue(world)
	var bed := _find(world, &"cama")
	assert_not_null(bed)
	if bed == null:
		_free_campaign(main)
		return
	world.player.position = bed.position + Vector2(0, 8)
	r = world.run_interaction(bed)
	assert_eq(r.event, &"sleep")
	assert_eq(world.flow.step, PrologueFlow.Step.SLEEP_WAIT)
	_close_dialogue(world)
	_run_for(world.flow, 0.1 + PrologueFlow.FADE_S + 0.1)
	# Escuro: já é dia e salvou (dentro: sem chuva nem neblina, luz do interior de dia).
	assert_eq(world.flow.step, PrologueFlow.Step.NOON)
	assert_eq(world.phase, CampaignWorld.PHASE_DAY)
	assert_false(world.night)
	assert_false(world.get_node("ScreenFx/Rain").visible, "sem chuva de dia")
	assert_false(world.fog.visible, "sem neblina dentro")
	assert_eq(world.get_node("CanvasModulate").color, LightConfig.ambient_profile(LightConfig.get_default(), "interior_dia"))
	assert_false(world.player.flashlight_on, "acorda com a lanterna apagada")
	assert_true(world.player.has_flashlight, "mas continua com ela")
	assert_false(bed.can_interact(), "cama só à noite")
	assert_true(world.has_checkpoint(), "save vira checkpoint")
	var saved := SaveState.read_file(TEST_SAVE)
	assert_eq(saved.get("world", {}).get("fase"), "dia", "fase no save")
	assert_eq(saved.get("mapa"), "motel", "salvou no motel")
	assert_true(CampaignWorld.has_save(TEST_SAVE))
	_run_for(world.flow, PrologueFlow.NOON_S + PrologueFlow.FADE_S + 0.2)
	assert_true(world.is_reading(), "fala de acordar")
	var bed_pos := world.player.position
	_free_campaign(main)

	# CONTINUAR (save existe): abre de dia, sem abertura, onde dormiu.
	main = _campaign()
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "motel")
	assert_eq(world.phase, CampaignWorld.PHASE_DAY, "continua de dia")
	assert_eq(world.flow.step, PrologueFlow.Step.FADE_IN, "sem abertura ao continuar")
	assert_true(world.player.position.distance_to(bed_pos) < 1.0, "no quarto do motel")
	assert_true(world.player.has_flashlight)
	assert_true(world.interactions.docs_read.is_empty())
	assert_eq(world.return_stack.size(), 1, "pilha no save")
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	assert_true(world.flow.is_idle())
	assert_false(world.is_reading(), "continuar não repete fala")
	# Sai pela porta da recepção: prólogo de dia, com neblina, na frente do motel.
	world.player.position = world.map.entry_point("porta")
	world._process(0.0)
	world.player.position = (Vector2(world.map.doors[0]["cell"]) + Vector2(0.5, 0.5)) * 16
	assert_true(world.check_doors(), "sai do motel")
	_run_for(world.flow, PrologueFlow.DOOR_FADE_S + 0.1)
	var pending := CampaignWorld.pending.duplicate(true)
	assert_eq(pending.get("mapa"), "prologo")
	_free_campaign(main)
	main = _campaign(pending)
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "prologo")
	assert_true(world.player.position.distance_to(world.map.entry_point("motel")) < 1.0, "na frente do motel")
	assert_eq(world.phase, CampaignWorld.PHASE_DAY)
	assert_true(world.fog.visible and not world.get_node("ScreenFx/Rain").visible)
	_run_for(world.flow, PrologueFlow.DOOR_FADE_S + 0.1)
	r = world.run_interaction(_find(world, &"trilha"))
	assert_eq(r.event, &"trail", "de dia: placa e viagem")
	assert_eq(world.flow.step, PrologueFlow.Step.TRAVEL_WAIT, "T-072: trilha leva à floresta")
	_close_dialogue(world)
	_run_for(world.flow, PrologueFlow.FADE_S + 0.3)
	assert_eq(world.flow.step, PrologueFlow.Step.TRAVEL_DARK)
	assert_true(CampaignWorld.has_save(TEST_SAVE), "viagem salva")
	CampaignWorld.pending = {}
	_free_campaign(main)
	SaveState.delete_file(TEST_SAVE)
