extends "res://tests/test_case.gd"
## Brilho em itens e pontos de interesse (T-120, decisão 66): quem brilha, quando some (pego,
## lido, forçado), volta certo do save, some em luta e vale em todos os mapas de data/mundo/.

const TEST_SAVE := "user://test_t120.save"
const ITEM := {"id": "balas_brilho", "celula": [2, 5], "tipo": "item", "item": "balas", "balas": 2}

var data := CombatData.load_default()


func _obj(d: Dictionary) -> Interactable:
	return Interactable.from_dict(d)


func test_blink_is_short_and_periodic() -> void:
	assert_eq(Glint.intensity(Glint.FLASH + 0.01, 0.0), 0.0, "apagado fora do brilho")
	assert_true(Glint.intensity(Glint.FLASH * 0.5, 0.0) > 0.99, "pico no meio do brilho")
	assert_eq(Glint.intensity(Glint.FLASH * 0.5 + Glint.PERIOD, 0.0), Glint.intensity(Glint.FLASH * 0.5, 0.0), "repete a cada PERIOD")
	assert_true(Glint.FLASH < Glint.PERIOD * 0.5, "curto")
	assert_eq(Glint.phase_for(&"a"), Glint.phase_for(&"a"), "fase estável")
	var phases := {}
	for id in ["doc_1", "doc_2", "bau", "salvar_igreja", "pe_de_cabra"]:
		var ph := Glint.phase_for(StringName(id))
		assert_true(ph >= 0.0 and ph < Glint.PERIOD)
		phases[ph] = true
	assert_true(phases.size() >= 4, "fases diferentes por objeto")
	assert_eq(Glint.star_rects(0.1).size(), 5, "fraco: miolo + braços de 1 px")
	assert_eq(Glint.star_rects(1.0).size(), 1 + 4 * Glint.ARM_PX, "pico: braços de ARM_PX")


func test_kinds_that_glint() -> void:
	for k in ["item", "documento", "salvar", "bau", "forcar"]:
		var o := _obj({"id": "x", "tipo": k})
		o._ready()
		assert_true(o.glints(), "%s brilha" % k)
		assert_true(o.get_node_or_null(NodePath(Glint.NODE_NAME)) is Glint, "%s ganha o Glint" % k)
		o.free()
	for k in ["fala", "cama", "trilha"]:
		var o := _obj({"id": "x", "tipo": k})
		o._ready()
		assert_false(o.glints(), "%s não brilha" % k)
		assert_false(o.get_node_or_null(NodePath(Glint.NODE_NAME)) is Glint)
		o.free()


func test_goes_out_when_used() -> void:
	var inter := Interactions.new()
	var item := _obj({"id": "i", "tipo": "item", "item": "balas"})
	inter.run(item, null)
	assert_false(item.glints(), "item pego")
	var doc := _obj({"id": "d", "tipo": "documento", "documento": "carta"})
	inter.run(doc, null)
	assert_false(doc.glints(), "documento lido")
	var force := _obj({"id": "f", "tipo": "forcar", "abre": "b"})
	inter.run(force, null)
	assert_true(force.glints(), "sem pé de cabra: segue brilhando")
	force.used = true
	assert_false(force.glints(), "forçado")
	var chest := _obj({"id": "c", "tipo": "bau"})
	var save := _obj({"id": "s", "tipo": "salvar"})
	inter.run(chest, null)
	inter.run(save, null)
	assert_true(chest.glints() and save.glints(), "baú e salvar brilham sempre")
	for o in [item, doc, force, chest, save]:
		o.free()


func test_hidden_in_fight_and_drawn_above_world() -> void:
	var main := _campaign({"mapa": "teste_interior"}, [ITEM])
	var world: CampaignWorld = main.get_node("Campaign")
	var it := _find(world, "balas_brilho")
	it._ready()
	var g: Glint = it.get_node(NodePath(Glint.NODE_NAME))
	g._ready()
	assert_eq(g.material.light_mode, CanvasItemMaterial.LIGHT_MODE_UNSHADED, "visível no escuro")
	assert_false(g.z_as_relative)
	assert_true(g.z_index > IsoMath.Z_MAX, "acima dos objetos do mundo")
	assert_eq(g.transform, IsoMath.inverse_basis(), "px de tela na posição do objeto")
	assert_true(g.active())
	world.turn.active = true
	assert_false(g.active(), "some em luta")
	world.turn.active = false
	assert_true(g.active())
	world.run_interaction(it)
	assert_false(g.active(), "some ao pegar")
	_free(main)


func test_document_read_elsewhere_and_save_load() -> void:
	SaveState.delete_file(TEST_SAVE)
	var doc_d := {"id": "doc_brilho", "celula": [3, 5], "tipo": "documento", "documento": "doc_brilho"}
	var main := _campaign({"mapa": "teste_interior"}, [ITEM, doc_d])
	var world: CampaignWorld = main.get_node("Campaign")
	var doc := _find(world, "doc_brilho")
	world.interactions.mark_read(&"doc_brilho")
	assert_false(doc.glints(), "documento já lido (Interactions) não brilha")
	world.interactions.docs_read.clear()
	assert_true(doc.glints())
	world.run_interaction(_find(world, "balas_brilho"))
	var ws := world.world_state()
	_free(main)

	main = _campaign({"mapa": "teste_interior"}, [ITEM, doc_d])
	world = main.get_node("Campaign")
	assert_true(_find(world, "balas_brilho").glints(), "mapa novo: brilha")
	world.apply_world_state(ws)
	assert_false(_find(world, "balas_brilho").glints(), "carregado: item pego não volta a brilhar")
	assert_true(_find(world, "doc_brilho").glints(), "carregado: documento não lido brilha")
	_free(main)
	SaveState.delete_file(TEST_SAVE)


## Todos os mapas: cada ponto de GLINT_KINDS ganha brilho sem editar o mapa; os outros não.
func test_all_maps() -> void:
	var kit := IsoKit.load_file()
	var dir := DirAccess.open("res://data/mundo")
	var total := 0
	for f in dir.get_files():
		if not f.ends_with(".json"):
			continue
		var m := WorldMap.load_file("res://data/mundo/" + f, kit)
		for d in m.interactions:
			var o := Interactable.from_dict(d, m.cell)
			o._ready()
			var want := Interactable.GLINT_KINDS.has(o.kind)
			assert_eq(o.get_node_or_null(NodePath(Glint.NODE_NAME)) is Glint, want, "%s/%s" % [f, o.id])
			if want:
				total += 1
			o.free()
	assert_true(total > 0, "há pontos que brilham nos mapas")


# --- Campanha mínima (como em test_save_point.gd) ---

func _campaign(pending := {}, extra: Array = []) -> Node:
	CampaignWorld.pending = pending
	var main: Node = load("res://src/core/campanha.tscn").instantiate()
	var world: CampaignWorld = main.get_node("Campaign")
	world.save_path = TEST_SAVE
	world.change_scene = false
	world.kit = IsoKit.load_file()
	world.resolve_start()
	world.load_map()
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
	return main


func _free(main: Node) -> void:
	var world: CampaignWorld = main.get_node("Campaign")
	world.turn.free()
	world.player.free()
	main.free()
	CampaignWorld.pending = {}


func _find(world: CampaignWorld, id: String) -> Interactable:
	for it in world.interactable_list():
		if String(it.id) == id:
			return it
	return null
