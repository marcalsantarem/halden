extends "res://tests/test_case.gd"
## Salvar à mão (T-105, decisão 61): interação "salvar" grava o save completo e o checkpoint de
## derrota no ponto; confirmação curta; usável de novo; não em luta. Morrer → CONTINUAR volta ao
## ponto com o estado salvo; CONTINUAR do menu (save em arquivo) também. Mapa `teste_interior`
## com o ponto injetado (o da igreja é do AG07).

const TEST_SAVE := "user://test_t105.save"
const SAVE_POINT := {"id": "salvar_teste", "celula": [3, 4], "tipo": "salvar"}

var data := CombatData.load_default()


func _campaign(pending := {}) -> Node:
	CampaignWorld.pending = pending
	var main: Node = load("res://src/core/campanha.tscn").instantiate()
	var world: CampaignWorld = main.get_node("Campaign")
	world.save_path = TEST_SAVE
	world.change_scene = false
	world.kit = IsoKit.load_file()
	world.resolve_start()
	world.load_map()
	world.map.interactions.append(SAVE_POINT.duplicate(true))
	world.add_interactables()
	var p := Player.new()
	p._ready()
	p.setup(data, "start_act1")
	CampaignWorld.start_without_items(p)
	p.position = world.map.spawn
	p.room = world
	world.player = p
	var tc := TurnController.new()
	tc.animate = false
	tc.setup(world, p, data)
	world.turn = tc
	world.set_phase(CampaignWorld.PHASE_NIGHT)
	if not world.start_snap.is_empty():
		world.load_game(world.start_snap)
	return main


func _free(main: Node) -> void:
	var world: CampaignWorld = main.get_node("Campaign")
	world.turn.free()
	world.player.free()
	main.free()
	CampaignWorld.pending = {}


func _point(world: CampaignWorld) -> Interactable:
	for it in world.interactable_list():
		if String(it.id) == "salvar_teste":
			return it
	return null


func test_contract() -> void:
	assert_true(Interactable.KINDS.has(&"salvar"))
	var obj := Interactable.from_dict({"id": "s", "celula": [1, 1], "tipo": "salvar", "fala": "x"})
	assert_eq(obj.kind, &"salvar")
	var it := Interactions.new()
	var r := it.run(obj, null)
	assert_eq(r.event, Interactions.EVENT_SAVE)
	assert_false(obj.used, "usável de novo")
	assert_true(obj.can_interact())
	obj.free()
	assert_eq(UiText.t(CampaignWorld.SAVE_DONE_KEY), "PROGRESSO SALVO", "chave na ui_pt_BR")


func test_save_die_continue() -> void:
	SaveState.delete_file(TEST_SAVE)
	var main := _campaign({"mapa": "teste_interior"})
	var world: CampaignWorld = main.get_node("Campaign")
	assert_eq(world.map_id(), "teste_interior")
	var obj := _point(world)
	assert_not_null(obj, "ponto de salvar vira Interactable")
	var here := Vector2(3.5, 4.5) * world.map.cell
	world.player.position = here
	world.player.bandages = 2
	Interactions.give_item(&"pe_de_cabra", world.player)
	var r := world.run_interaction(obj)
	assert_eq(r.event, Interactions.EVENT_SAVE)
	assert_true((r.lines as Array).has(UiText.t(CampaignWorld.SAVE_DONE_KEY)), "confirmação curta")
	assert_eq(world.checkpoint.get("checkpoint"), "salvar_teste", "checkpoint de derrota no ponto")
	var saved := SaveState.read_file(TEST_SAVE)
	assert_eq(saved.get("mapa"), "teste_interior", "save completo no arquivo")
	assert_eq(SaveState.to_vec(saved["player"]["pos"]), here)
	assert_false(obj.used)

	# Usável de novo: o segundo save vale sobre o primeiro.
	world.player.bandages = 3
	r = world.run_interaction(obj)
	assert_eq(r.event, Interactions.EVENT_SAVE, "salva de novo")
	assert_eq(int(SaveState.read_file(TEST_SAVE)["player"]["items"]["bandages"]), 3)

	# Em luta: nada acontece.
	world.player.bandages = 0
	world.turn.active = true
	r = world.run_interaction(obj)
	assert_eq(r.event, &"", "não salva em luta")
	assert_true((r.lines as Array).is_empty())
	assert_eq(int(SaveState.read_file(TEST_SAVE)["player"]["items"]["bandages"]), 3, "save intacto")
	world.turn.active = false

	# Morre longe do ponto: CONTINUAR volta à igreja (ponto) com o estado salvo.
	world.player.position = here + Vector2(64, 0)
	world.player.hp = 0
	assert_true(world.continue_from_checkpoint(), "CONTINUAR")
	assert_eq(world.player.position, here)
	assert_eq(world.player.hp, world.player.max_hp)
	assert_eq(world.player.bandages, 3)
	assert_true((world.player.weapons as Array).has(&"crowbar"))
	_free(main)

	# CONTINUAR do menu: abre no ponto, com o estado salvo.
	main = _campaign()
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "teste_interior", "CONTINUAR no mapa salvo")
	assert_eq(world.player.position, here)
	assert_eq(world.player.bandages, 3)
	assert_true((world.player.weapons as Array).has(&"crowbar"))
	assert_eq(world.checkpoint.get("checkpoint"), "salvar_teste")
	_free(main)
	SaveState.delete_file(TEST_SAVE)
