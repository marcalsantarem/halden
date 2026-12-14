extends "res://tests/test_case.gd"
## Salvar à mão (T-105, decisão 61): interação "salvar" grava o save completo e o checkpoint de
## derrota no ponto; confirmação curta; usável de novo; não em luta. Morrer → CONTINUAR volta ao
## ponto com o estado salvo; CONTINUAR do menu (save em arquivo) também. Mapa `teste_interior`
## com o ponto injetado (o da igreja é do AG07).

const TEST_SAVE := "user://test_t105.save"
const SAVE_POINT := {"id": "salvar_teste", "celula": [3, 4], "tipo": "salvar"}

var data := CombatData.load_default()


func _campaign(pending := {}, extra: Array = []) -> Node:
	CampaignWorld.pending = pending
	var main: Node = load("res://src/core/campanha.tscn").instantiate()
	var world: CampaignWorld = main.get_node("Campaign")
	world.save_path = TEST_SAVE
	world.change_scene = false
	world.kit = IsoKit.load_file()
	world.resolve_start()
	world.load_map()
	world.map.interactions.append(SAVE_POINT.duplicate(true))
	world.map.interactions.append_array(extra.duplicate(true))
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


func _item(world: CampaignWorld, id: String) -> Interactable:
	for it in world.interactable_list():
		if String(it.id) == id:
			return it
	return null


const AMMO := {"id": "balas_teste", "celula": [2, 5], "tipo": "item", "item": "balas", "balas": 4}


## T-107 (K2 do qa-M6): sair do mapa do save manual não o substitui; morrer fora e CONTINUAR
## volta ao ponto (a cena recarrega no mapa dele); item pego fora entra no save; a viagem
## seguinte (de outro mapa) volta a gravar.
func test_manual_save_survives_exit_and_death_elsewhere() -> void:
	SaveState.delete_file(TEST_SAVE)
	var main := _campaign({"mapa": "teste_interior"})
	var world: CampaignWorld = main.get_node("Campaign")
	var here := Vector2(3.5, 4.5) * world.map.cell + Vector2(8, 0)
	world.player.position = here
	world.player.bandages = 2
	assert_eq(world.run_interaction(_point(world)).event, Interactions.EVENT_SAVE)
	assert_true(bool(world.checkpoint.get(CampaignWorld.MANUAL_KEY)), "save de ponto marcado")
	assert_true(world.keeps_save())
	var snap := world.travel("ruas", "igreja")
	var file := SaveState.read_file(TEST_SAVE)
	assert_eq(file.get("mapa"), "teste_interior", "sair não sobrescreve o save manual")
	assert_eq(file.get("checkpoint"), "salvar_teste")
	_free(main)

	main = _campaign(snap, [AMMO])
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "ruas")
	assert_eq(world.checkpoint.get("mapa"), "teste_interior", "checkpoint da morte segue o save manual")
	assert_false(world.keeps_save(), "fora do mapa do save: a próxima viagem grava")
	var reserve := world.player.reserve
	world.run_interaction(_item(world, "balas_teste"))
	assert_eq(world.player.reserve, reserve + 4)
	file = SaveState.read_file(TEST_SAVE)
	assert_eq(file.get("mapa"), "teste_interior", "item pego não muda o ponto de volta")
	assert_eq(int(file["player"]["reserve"]), reserve + 4, "item pego vai para o save")
	assert_true((file["world"]["mapas"]["ruas"]["used"] as Array).has("balas_teste"))
	world.player.bandages = 0
	world.player.hp = 0
	assert_true(world.continue_from_checkpoint(), "CONTINUAR")
	var back := CampaignWorld.pending.duplicate(true)
	assert_eq(back.get("mapa"), "teste_interior", "recarrega no mapa do save")
	_free(main)

	main = _campaign(back)
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "teste_interior")
	assert_eq(world.player.position, here, "volta ao ponto salvo")
	assert_eq(world.player.hp, world.player.max_hp)
	assert_eq(world.player.bandages, 2, "estado do save")
	assert_eq(world.player.reserve, reserve + 4, "item pego depois do save não se perde")
	assert_eq(world.checkpoint.get("checkpoint"), "salvar_teste")
	_free(main)

	# Mapa de fora (sem save nele): a viagem grava (save automático mais novo vale).
	main = _campaign(snap)
	world = main.get_node("Campaign")
	world.travel("teste_interior", "porta")
	assert_eq(SaveState.read_file(TEST_SAVE).get("checkpoint"), "mapa", "viagem de outro mapa grava")
	_free(main)
	SaveState.delete_file(TEST_SAVE)


## T-107 (K3 do qa-M6): save automático ao entrar numa casa; itens pegos ali ficam no save
## (inventário e marca de pego): morrer → CONTINUAR e CONTINUAR do menu abrem na entrada com eles.
func test_items_picked_inside_kept_on_continue() -> void:
	SaveState.delete_file(TEST_SAVE)
	var main := _campaign({"mapa": "teste_interior"})
	var world: CampaignWorld = main.get_node("Campaign")
	var snap := world.travel("teste_interior", "porta")  # como entrar pela porta da casa
	_free(main)

	main = _campaign(snap, [AMMO])
	world = main.get_node("Campaign")
	var entry := world.map.entry_point("porta")
	assert_eq(world.player.position, entry)
	assert_false(world.player.has_flashlight)
	var reserve := world.player.reserve
	world.player.position = entry + Vector2(-16, -24)
	world.run_interaction(_item(world, "lanterna_teste"))
	world.run_interaction(_item(world, "balas_teste"))
	assert_true(world.player.has_flashlight)
	world.player.hp = 0
	assert_true(world.continue_from_checkpoint())
	assert_eq(world.player.position, entry, "morte: volta à entrada")
	assert_true(world.player.has_flashlight, "morte: lanterna pega fica")
	assert_eq(world.player.reserve, reserve + 4, "morte: balas pegas ficam")
	assert_true(_item(world, "lanterna_teste").used, "morte: item não reaparece")
	_free(main)

	main = _campaign({}, [AMMO])  # CONTINUAR do menu (arquivo)
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "teste_interior")
	assert_eq(world.player.position, entry, "menu: abre na entrada")
	assert_true(world.player.has_flashlight, "menu: lanterna pega fica")
	assert_eq(world.player.reserve, reserve + 4, "menu: balas pegas ficam")
	assert_true(_item(world, "lanterna_teste").used, "menu: lanterna não reaparece")
	assert_true(_item(world, "balas_teste").used, "menu: balas não reaparecem")
	_free(main)
	SaveState.delete_file(TEST_SAVE)
