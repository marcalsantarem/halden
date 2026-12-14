extends "res://tests/test_case.gd"
## Igreja da Colina por dentro (T-098; decisões 44, 56, 58; roteiro 7.5): dados, falas ao entrar
## (igreja_ver + igreja_porta + igreja_dentro), peças (nave, altar, velas, cobertores, água lacrada, sacristia), o baú
## (peça bau_igreja + interação "bau" da T-101) e o fim do Ato I (colchonete = trilha com destino "fim":
## primeira_noite_1..3, escurece, CONTINUA..., apaga o save). Percurso ruas → igreja → fim.

const TEST_SAVE := "user://test_t098_igreja.save"
const END_LINES := "primeira_noite_1+primeira_noite_2+primeira_noite_3"


func _run_for(flow: PrologueFlow, seconds: float, dt := 0.05) -> void:
	for i in int(ceil(seconds / dt)):
		flow.tick(dt)


## CAMPANHA fora da árvore com os passos do _ready (como em test_posto.gd).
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


func _close(world: CampaignWorld) -> void:
	for i in 30:
		if not world.is_reading():
			return
		if world.ui.reading.mode == ReadingState.Mode.DOCUMENT:
			world.ui.close_document()
		else:
			world.ui.advance_dialogue()


func _line(world: CampaignWorld) -> String:
	return world.ui.reading.lines[0] if world.is_reading() and not world.ui.reading.lines.is_empty() else ""


func _by_id(world: CampaignWorld, id: String) -> Interactable:
	for it in world.interactable_list():
		if String(it.id) == id:
			return it
	return null


func _nav_of(m: WorldMap) -> NavGrid:
	return CampaignWorld.build_fast_nav(m.world_rect, m.solid_rects(), Player.RADIUS + 0.5)


func _reaches(nav: NavGrid, from: Vector2, to: Vector2) -> bool:
	if nav._blocked(to):
		return false
	var path := nav.path(from, to)
	return nav.clear(from, to) or (path.size() > 0 and path[-1].distance_to(to) < 1.0)


func _center(c: Variant) -> Vector2:
	return (Vector2(float(c[0]), float(c[1])) + Vector2(0.5, 0.5)) * 16.0


## Ponto livre ao lado do objeto (até 22 px), alcançável de from.
func _stand(nav: NavGrid, p: Vector2, from: Vector2) -> Vector2:
	for r in [0.0, 8.0, 10.0, 12.0, 14.0, 16.0, 18.0, 20.0, 22.0]:
		for k in 16:
			var c: Vector2 = p + Vector2.from_angle(TAU * k / 16.0) * r
			if _reaches(nav, from, c):
				return c
	return Vector2.INF


func _visit(world: CampaignWorld, nav: NavGrid, id: String) -> Dictionary:
	var it := _by_id(world, id)
	assert_not_null(it, "interação " + id)
	if it == null:
		return {}
	var pos := _stand(nav, it.position, world.player.position)
	assert_true(pos != Vector2.INF, "dá para chegar andando: " + id)
	if pos == Vector2.INF:
		return {}
	world.player.position = pos
	var near: Interactable = null
	for o: Interactable in world.interactable_list():
		if near == null or o.position.distance_to(pos) < near.position.distance_to(pos):
			near = o
	assert_true(near == it, "o mais perto é " + id)
	var r := world.run_interaction(it)
	_close(world)
	return r


## Anda até a porta para dest (a de id door_id, se dado), pisa nela e abre a cena do outro lado.
func _through_door(main: Node, dest: String, door_id := "") -> Node:
	var world: CampaignWorld = main.get_node("Campaign")
	var door := {}
	for d: Dictionary in world.map.doors:
		if d["destino"] == dest and (door_id == "" or d["id"] == door_id):
			door = d
	assert_false(door.is_empty(), "porta para " + dest)
	var c: Vector2 = (Vector2(door.get("cell", Vector2i.ZERO)) + Vector2(0.5, 0.5)) * 16.0
	assert_true(_reaches(_nav_of(world.map), world.player.position, c), "chega andando na porta para " + dest)
	world.check_doors()  # fora das portas: arma
	world.player.position = c
	world.check_doors()
	_run_for(world.flow, PrologueFlow.DOOR_FADE_S + 0.1)
	var pending := CampaignWorld.pending.duplicate(true)
	assert_eq(pending.get("mapa"), dest, "atravessou para " + dest)
	_free(main)
	main = _campaign(pending)
	_run_for(main.get_node("Campaign").flow, PrologueFlow.DOOR_FADE_S + 0.1)
	return main


func test_igreja_map_data() -> void:
	var kit := IsoKit.load_file()
	var inter := Interactions.load_file()
	CampaignWorld.add_texts(inter, CampaignWorld.TEXTS_FMT % "ruas")
	var ruas := WorldMap.load_file(WorldMap.path_for("ruas"), kit)
	var m := WorldMap.load_file(WorldMap.path_for("igreja"), kit)
	assert_true(m.errors.is_empty(), "igreja sem erros: %s" % [m.errors])
	assert_eq(m.phase, "dia", "fim de tarde, como as ruas")
	assert_eq(m.texts, "ruas")
	assert_true(m.interior)
	assert_false(m.roof_hides)
	assert_true(m.pieces.size() > 100 and m.decals.size() >= 2, "detalhada")
	for r in ["nave", "presbiterio", "sacristia"]:
		assert_true(m.rooms.has(r), "cômodo " + r)
	var walls := 0
	var count := {}
	for p in m.pieces:
		var n := String(p["peca"])
		if n.begins_with("parede_igreja_int_"):
			walls += 1
		for k in ["banco_igreja", "altar_x", "velas_altar", "castical", "velas_chao", "cruz_parede", "pulpito",
				"pia_batismal", "colchonete", "garrafas_lacradas", "caixas_doacao", "armario_sacristia",
				"mesa_sacristia", "bau_igreja"]:
			if n.begins_with(k):
				count[k] = int(count.get(k, 0)) + 1
	assert_true(walls >= 30, "paredes da igreja (%d)" % walls)
	for k in ["banco_igreja", "altar_x", "velas_altar", "castical", "velas_chao", "cruz_parede", "pulpito",
			"pia_batismal", "colchonete", "garrafas_lacradas", "caixas_doacao", "armario_sacristia",
			"mesa_sacristia", "bau_igreja"]:
		assert_true(int(count.get(k, 0)) >= 1, "peça " + k)
	assert_true(int(count.get("banco_igreja", 0)) >= 10, "bancos da nave")
	var decal_cob := false
	for d in m.decals:
		decal_cob = decal_cob or d["peca"] == "decal_cobertores"
	assert_true(decal_cob, "cobertores no chão")
	# Chegada: falas da igreja; porta para as ruas e de volta.
	assert_eq(m.entry_line("porta"), "igreja_ver+igreja_porta+igreja_dentro")
	assert_eq(inter.lines(m.entry_line("porta")), inter.lines("igreja_ver") + inter.lines("igreja_porta") + inter.lines("igreja_dentro"))
	var out := {}
	for d: Dictionary in m.doors:
		if d["destino"] == "ruas":
			out = d
	assert_eq(out.get("entrada"), "igreja", "sai na frente da igreja")
	assert_true(ruas.entries.has("igreja"))
	assert_true(ruas.door_at(ruas.entry_point("igreja")).is_empty(), "chega fora da porta nas ruas")
	var into := []
	for d: Dictionary in ruas.doors:
		if d["destino"] == "igreja":
			into.append(d)
	assert_eq(into.size(), 1, "uma porta nas ruas")
	assert_eq(into[0].get("entrada"), "porta")
	assert_true(m.door_at(m.entry_point("porta")).is_empty(), "entra fora da porta")
	# Baú (T-101): interação "bau" em cima da peça, na sacristia.
	var by := {}
	for d in m.interactions:
		by[String(d["id"])] = d
	var bau: Dictionary = by.get("bau_igreja", {})
	assert_eq(bau.get("tipo"), "bau", "baú da T-101")
	var on_piece := false
	for p in m.pieces:
		if String(p["peca"]).begins_with("bau_igreja"):
			var c := Vector2(float(bau["celula"][0]) + 0.5, float(bau["celula"][1]) + 0.5) * 16.0
			on_piece = on_piece or (p["box"] as Rect2).grow(1.0).has_point(c)
	assert_true(on_piece, "interação sobre a peça do baú")
	assert_eq(m.room_at(_center(bau["celula"])), "sacristia", "baú na sacristia")
	# T-104 (decisão 61): kit e balas na sacristia; salvar à mão diante do altar (tipo da T-105).
	var kit_it: Dictionary = by.get("armario_sacristia", {})
	assert_eq([kit_it.get("tipo"), kit_it.get("item")], ["item", "kit"])
	assert_false(inter.lines(String(kit_it.get("fala", ""))).is_empty(), "fala do kit")
	var ammo: Dictionary = by.get("mesa_sacristia", {})
	assert_eq([ammo.get("tipo"), ammo.get("item"), ammo.get("balas")], ["item", "balas", 4.0])
	for d: Dictionary in [kit_it, ammo]:
		assert_eq(m.room_at(_center(d["celula"])), "sacristia", "na sacristia: " + String(d["id"]))
	var save: Dictionary = by.get("salvar_igreja", {})
	assert_eq(save.get("tipo"), "salvar")
	assert_eq(m.room_at(_center(save["celula"])), "presbiterio", "salvar no presbitério")
	var altar := Vector2.INF
	for p in m.pieces:
		if String(p["peca"]).begins_with("altar_x"):
			altar = (p["box"] as Rect2).get_center()
	assert_true(altar.distance_to(_center(save["celula"])) < 3 * 16.0, "salvar perto do altar")
	# Fim do Ato I: colchonete = trilha para o fim, com as falas da primeira noite.
	var bed: Dictionary = by.get("dormir_igreja", {})
	assert_eq([bed.get("tipo"), bed.get("destino"), bed.get("fala")], ["trilha", CampaignWorld.END, END_LINES])
	var on_bed := false
	for p in m.pieces:
		if String(p["peca"]).begins_with("colchonete"):
			on_bed = on_bed or (p["box"] as Rect2).grow(1.0).has_point(_center(bed["celula"]))
	assert_true(on_bed, "no colchonete")
	for k in ["primeira_noite_1", "primeira_noite_2", "primeira_noite_3"]:
		assert_false(inter.lines(k).is_empty(), "fala " + k)
	assert_eq(inter.lines(END_LINES).size(), 4, "as três falas em sequência")
	# Alcance andando: da entrada, todas as interações e a porta.
	var nav := _nav_of(m)
	var start := m.entry_point("porta")
	assert_false(nav._blocked(start), "entrada livre")
	for d in m.interactions:
		assert_true(_stand(nav, _center(d["celula"]), start) != Vector2.INF, "chega em " + String(d["id"]))
	for d: Dictionary in m.doors:
		assert_true(_stand(nav, _center([d["cell"].x, d["cell"].y]), start) != Vector2.INF, "chega na porta")


## Ruas → porta da igreja → chega com as falas → baú na sacristia → colchonete: primeira noite,
## escurece, tela "FIM DO ATO I" e o save fica (marcado, T-112). O fim do Ato I.
func test_walk_to_end_of_act1() -> void:
	SaveState.delete_file(TEST_SAVE)
	SaveState.write_file(TEST_SAVE, {"version": SaveState.VERSION, "mapa": "ruas", "entrada": "posto",
			"player": {"pos": [0, 0]}, "world": {"fase": "dia"}})
	var main := _campaign()
	var world: CampaignWorld = main.get_node("Campaign")
	assert_eq(world.map_id(), "ruas")
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	_close(world)

	main = _through_door(main, "igreja")
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "igreja")
	assert_true(world.map.interior)
	assert_eq(world.phase, CampaignWorld.PHASE_DAY)
	assert_true(world.is_reading(), "fala ao entrar")
	assert_eq(world.ui.reading.lines, world.interactions.lines("igreja_ver+igreja_porta+igreja_dentro"))
	_close(world)
	assert_eq(SaveState.read_file(TEST_SAVE).get("mapa"), "igreja", "save já na igreja")
	var nav := _nav_of(world.map)
	var bau := _by_id(world, "bau_igreja")
	assert_not_null(bau, "baú na sacristia")
	if bau != null:
		assert_eq(bau.kind, &"bau")
		assert_true(_stand(nav, bau.position, world.player.position) != Vector2.INF, "chega no baú")

	# Colchonete: primeira noite e fim do Ato I.
	var ended := [0]
	world.flow.prologue_ended.connect(func(): ended[0] += 1)
	var bed := _by_id(world, "dormir_igreja")
	assert_not_null(bed)
	var pos := _stand(nav, bed.position, world.player.position)
	assert_true(pos != Vector2.INF, "chega no colchonete")
	world.player.position = pos
	var r := world.run_interaction(bed)
	assert_eq(r.get("lines"), world.interactions.lines(END_LINES), "primeira noite")
	assert_eq(r.get("event"), &"trail")
	assert_eq(world.ui.reading.lines[0], world.interactions.lines("primeira_noite_1")[0])
	_run_for(world.flow, PrologueFlow.FADE_S + 0.2)
	assert_eq(world.flow.step, PrologueFlow.Step.END_WAIT, "espera as falas fecharem")
	_close(world)
	_run_for(world.flow, PrologueFlow.FADE_S + 0.2)
	assert_eq(world.flow.step, PrologueFlow.Step.END_SCREEN, "tela FIM DO ATO I")
	assert_eq(ended[0], 0)
	_run_for(world.flow, PrologueFlow.END_AUTO_S + 0.2)
	assert_eq(ended[0], 1, "fim do Ato I")
	assert_true(ActEnd.is_done(TEST_SAVE), "T-112: Ato I marcado no save")
	assert_eq(SaveState.read_file(TEST_SAVE).get("mapa"), "igreja", "save mantido para o Ato II")
	_free(main)
	SaveState.delete_file(TEST_SAVE)
