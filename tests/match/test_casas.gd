extends "res://tests/test_case.gd"
## Interiores das casas 1–3 das ruas (T-097; decisões 44, 56, 58): Aldin (térrea), Holm e Varga
## (sobrados com o andar de cima em mapa próprio, escada_casa/escada_casa_descida). Dados, textos,
## portas e volta (ruas ↔ térreo ↔ andar de cima), documento da agenda, item da casa (pouco) e
## alcance andando; percurso ruas → Holm (agenda, escada) → ruas → Varga pelos fundos (balas) → ruas.

const TEST_SAVE := "user://test_t097.save"
const HOUSES := ["casa_aldin", "casa_holm", "casa_varga"]
const UPSTAIRS := {"casa_holm": "casa_holm_cima", "casa_varga": "casa_varga_cima"}
const STYLE := {"casa_aldin": "casa_azul", "casa_holm": "casa_branca", "casa_holm_cima": "casa_branca",
		"casa_varga": "casa_velha", "casa_varga_cima": "casa_velha"}
const STAIR_GAP := 3.0  ## T-108: distância mínima (células) da chegada "escada" à porta da escada.
const MAPS := ["casa_aldin", "casa_holm", "casa_holm_cima", "casa_varga", "casa_varga_cima"]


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


func test_casas_maps_data() -> void:
	var kit := IsoKit.load_file()
	var inter := Interactions.load_file()
	CampaignWorld.add_texts(inter, CampaignWorld.TEXTS_FMT % "ruas")
	var maps := {"ruas": WorldMap.load_file(WorldMap.path_for("ruas"), kit)}
	for id: String in MAPS:
		var m := WorldMap.load_file(WorldMap.path_for(id), kit)
		maps[id] = m
		assert_true(m.errors.is_empty(), "%s sem erros: %s" % [id, m.errors])
		assert_eq(m.phase, "dia", id + ": fim de tarde, como as ruas")
		assert_eq(m.texts, "ruas", id + ": textos das ruas")
		assert_true(m.interior, id + ": interior")
		assert_false(m.roof_hides, id)
		assert_true(m.pieces.size() > 60 and m.decals.size() >= 2, id + ": detalhado")
		assert_true(m.rooms.size() >= 3, id + ": cômodos")
		# Arquitetura da fachada da T-096: paredes de dentro do estilo da casa.
		var walls := 0
		for p in m.pieces:
			if String(p["peca"]).begins_with("parede_%s_int_" % STYLE[id]):
				walls += 1
		assert_true(walls >= 15, "%s: paredes de %s (%d)" % [id, STYLE[id], walls])
		for d in m.interactions:
			for k in ["fala", "fala_depois"]:
				if d.has(k):
					assert_false(inter.lines(String(d[k])).is_empty(), "%s: fala %s" % [id, d[k]])
			if d.has("documento"):
				assert_true(inter.documents.has(String(d["documento"])), "%s: documento %s" % [id, d["documento"]])
		for e: String in m.entries:
			var l := m.entry_line(e)
			if l != "":
				assert_false(inter.lines(l).is_empty(), "%s: fala de chegada %s" % [id, l])
	# Portas: ida e volta coerentes (cada destino tem a entrada pedida, fora da porta); toda casa
	# sai para as ruas na entrada dela; sobrados: escada nos dois andares.
	for id: String in MAPS + ["ruas"]:
		for d: Dictionary in (maps[id] as WorldMap).doors:
			var dest: WorldMap = maps.get(d["destino"])
			if dest == null:
				continue  # portas das ruas para outros interiores (outras tasks)
			assert_true(dest.entries.has(d["entrada"]), "%s → %s: entrada %s" % [id, d["destino"], d["entrada"]])
			assert_true(dest.door_at(dest.entry_point(d["entrada"])).is_empty(), "%s → %s: chega fora da porta" % [id, d["destino"]])
	for id: String in HOUSES:
		var m: WorldMap = maps[id]
		var out := {}
		for d: Dictionary in m.doors:
			if d["destino"] == "ruas":
				out = d
		assert_eq(out.get("entrada"), id, id + ": sai na frente dela nas ruas")
		var into := 0
		for d: Dictionary in (maps["ruas"] as WorldMap).doors:
			into += 1 if d["destino"] == id else 0
		assert_eq(into, 1, id + ": uma porta nas ruas")
	for id: String in UPSTAIRS:
		var up: String = UPSTAIRS[id]
		for pair in [[id, up, "escada_casa_x"], [up, id, "escada_casa_descida_x"]]:
			var m: WorldMap = maps[pair[0]]
			var has_stairs := false
			for p in m.pieces:
				has_stairs = has_stairs or p["peca"] == pair[2]
			assert_true(has_stairs, "%s: %s" % [pair[0], pair[2]])
			var to := []
			for d: Dictionary in m.doors:
				if d["destino"] == pair[1]:
					to.append(d["entrada"])
			assert_eq(to, ["escada"], "%s → %s pela escada" % [pair[0], pair[1]])
			# T-108 (K4 do qa-M6): chega a STAIR_GAP+ células da porta da escada (não volta sem querer).
			var e := m.entry_point("escada")
			for d: Dictionary in m.doors:
				if d["destino"] == pair[1]:
					var r: Rect2 = d["rect"]
					var gap := e.distance_to(e.clamp(r.position, r.end)) / m.cell
					assert_true(gap >= STAIR_GAP, "%s: chegada da escada a %.2f células da porta" % [pair[0], gap])
	assert_eq(maps["casa_aldin"].entry_line("porta"), "casa_aberta", "Aldin: porta destrancada")
	# Traços das famílias.
	var want := {"casa_aldin": ["beliche_meninos", "poster_foguete", "bau_brinquedos", "geladeira_desenhos"],
			"casa_holm": ["mesinha_remedios", "galoes_fileira", "poltrona_manta", "fogao_casa_panela"],
			"casa_varga": ["barricada", "cama_hospitalar", "suporte_soro", "cadeira_rodas"]}
	for id: String in want:
		for k: String in want[id]:
			var found := false
			for p in (maps[id] as WorldMap).pieces:
				found = found or String(p["peca"]).begins_with(k)
			assert_true(found, "%s: %s" % [id, k])
	# Documentos e itens: agenda na casa do Holm; no máximo um item por casa (os dois andares).
	var docs := {}
	for id: String in HOUSES:
		var items := 0
		for mid: String in [id, UPSTAIRS.get(id, "")]:
			if mid == "":
				continue
			for d in (maps[mid] as WorldMap).interactions:
				if d.has("documento"):
					docs[String(d["documento"])] = id
				if String(d.get("tipo", "")) == "item":
					items += 1
					assert_true([String(Interactions.ITEM_BANDAGE), String(Interactions.ITEM_AMMO)].has(String(d.get("item"))), "curativo ou balas")
					assert_true(int(d.get("balas", 0)) <= 3, "pouco")
		assert_true(items <= 1, id + ": no máximo um item")
		assert_eq(items, 1, id + ": um item (T-104, decisão 61)")
	assert_eq(docs.get("agenda_holm"), "casa_holm", "agenda do Holm na mesa da sala")
	assert_eq(CampaignWorld.documents_total(), 16, "agenda já contada nos textos das ruas")
	# Alcance andando: de cada entrada, todas as interações e portas.
	for id: String in MAPS:
		var m: WorldMap = maps[id]
		var nav := _nav_of(m)
		var goals: Array = []
		for d in m.interactions:
			goals.append(_center(d["celula"]))
		for d: Dictionary in m.doors:
			goals.append(_center([d["cell"].x, d["cell"].y]))
		for e: String in m.entries:
			assert_false(nav._blocked(m.entry_point(e)), "%s: entrada %s livre" % [id, e])
			for g: Vector2 in goals:
				assert_true(_stand(nav, g, m.entry_point(e)) != Vector2.INF, "%s: de %s chega em %s" % [id, e, g / 16.0])


## Ruas → Aldin → ruas; → Holm (agenda, galões, sobe e desce) → ruas; → Varga pelos fundos
## (barricada, sobe, balas uma vez, desce) → ruas. Pilha de retorno vazia no fim.
func test_walk_houses() -> void:
	SaveState.delete_file(TEST_SAVE)
	SaveState.write_file(TEST_SAVE, {"version": SaveState.VERSION, "mapa": "ruas", "entrada": "posto",
			"player": {"pos": [0, 0]}, "world": {"fase": "dia"}})
	var main := _campaign()
	var world: CampaignWorld = main.get_node("Campaign")
	assert_eq(world.map_id(), "ruas")
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	_close(world)

	# Aldin: porta destrancada.
	main = _through_door(main, "casa_aldin")
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "casa_aldin")
	assert_true(world.map.interior)
	assert_eq(_line(world), world.interactions.lines("casa_aberta")[0])
	_close(world)
	var reserve0: int = world.player.reserve
	_visit(world, _nav_of(world.map), "gaveta_aldin")
	assert_eq(world.player.reserve, reserve0 + 3, "T-104: três balas no criado-mudo")
	main = _through_door(main, "ruas")
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "ruas")
	assert_true(world.return_stack.is_empty(), "pilha vazia na rua")
	assert_true(world.map.door_at(world.player.position).is_empty(), "fora da porta")

	# Holm: silêncio; agenda e galões; escada para cima e de volta.
	main = _through_door(main, "casa_holm")
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "casa_holm")
	assert_eq(_line(world), world.interactions.lines("casa_silencio")[0])
	_close(world)
	var nav := _nav_of(world.map)
	_visit(world, nav, "agenda_holm")
	assert_true(world.interactions.docs_read.has(&"agenda_holm"), "leu a agenda")
	var r := _visit(world, nav, "galoes_cozinha")
	assert_eq(r.get("lines"), world.interactions.lines("agua_galoes"))
	main = _through_door(main, "casa_holm_cima")
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "casa_holm_cima")
	assert_true(world.player.position.distance_to(world.map.entry_point("escada")) < 1.0, "chega no topo da escada")
	var bandages: int = world.player.bandages
	r = _visit(world, _nav_of(world.map), "armario_holm")
	assert_eq(r.get("lines"), world.interactions.lines("curativo_achado"))
	assert_eq(world.player.bandages, bandages + 1, "T-104: curativo no banheiro")
	main = _through_door(main, "casa_holm")
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "casa_holm")
	assert_true(world.map.door_at(world.player.position).is_empty(), "desce fora da porta")
	assert_true(_by_id(world, "galoes_cozinha").used, "estado do térreo")
	assert_eq(world.return_stack.size(), 1, "só as ruas na pilha")
	main = _through_door(main, "ruas")
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "ruas")
	assert_true(world.return_stack.is_empty())

	# Varga: frente pregada (fala); entra pelos fundos; barricada; balas no andar de cima.
	nav = _nav_of(world.map)
	r = _visit(world, nav, "porta_varga")
	assert_eq(r.get("lines"), world.interactions.lines("casa_barricada"))
	main = _through_door(main, "casa_varga", "porta_varga_fundos")
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "casa_varga")
	_close(world)
	nav = _nav_of(world.map)
	r = _visit(world, nav, "barricada_varga")
	assert_eq(r.get("lines"), world.interactions.lines("casa_barricada"))
	main = _through_door(main, "casa_varga_cima")
	world = main.get_node("Campaign")
	nav = _nav_of(world.map)
	var reserve: int = world.player.reserve
	_visit(world, nav, "gaveta_varga")
	assert_eq(world.player.reserve, reserve + 3, "três balas")
	_visit(world, nav, "gaveta_varga")
	assert_eq(world.player.reserve, reserve + 3, "uma vez só")
	main = _through_door(main, "casa_varga")
	world = main.get_node("Campaign")
	main = _through_door(main, "ruas")
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "ruas")
	assert_true(world.return_stack.is_empty())
	assert_true(world.player.position.distance_to(world.map.entry_point("casa_varga")) < 24.0, "volta nos fundos dos Varga")
	assert_eq(world.player.reserve, reserve + 3, "inventário viajou")
	_free(main)
	SaveState.delete_file(TEST_SAVE)
