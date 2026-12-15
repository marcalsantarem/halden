extends "res://tests/test_case.gd"
## Interiores das casas 4–7 das ruas (T-098; decisões 44, 56, 58, 59): Fenwick (sobrado, andar de cima
## em mapa próprio), Quill, Dunn e Strand (térreas). Dados, textos, portas e volta, documentos da água
## (Strand), item raro (balas do Dunn) e alcance andando; percurso ruas → Fenwick (sobe e desce) → ruas
## → Strand (carta e resposta) → ruas → Dunn (balas uma vez) → ruas → Quill → ruas.

const TEST_SAVE := "user://test_t098_casas.save"
const HOUSES := ["casa_fenwick", "casa_quill", "casa_dunn", "casa_strand"]
const UPSTAIRS := {"casa_fenwick": "casa_fenwick_cima"}
const STYLE := {"casa_fenwick": "casa_tijolo", "casa_fenwick_cima": "casa_tijolo", "casa_quill": "casa_chale",
		"casa_dunn": "casa_verde", "casa_strand": "casa_reboco"}
const STAIR_GAP := 3.0  ## T-108: distância mínima (células) da chegada "escada" à porta da escada.
const MAPS := ["casa_fenwick", "casa_fenwick_cima", "casa_quill", "casa_dunn", "casa_strand"]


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


func test_casas_4_7_maps_data() -> void:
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
	# Arquiteturas distintas entre si e das casas 1–3.
	var styles := {}
	for id: String in HOUSES:
		styles[STYLE[id]] = true
	assert_eq(styles.size(), 4, "quatro estilos")
	for s: String in ["casa_azul", "casa_branca", "casa_velha"]:
		assert_false(styles.has(s), "estilo das casas 1–3: " + s)
	# Portas: ida e volta coerentes; toda casa sai para as ruas na entrada dela; sobrado: escada.
	for id: String in MAPS + ["ruas"]:
		for d: Dictionary in (maps[id] as WorldMap).doors:
			var dest: WorldMap = maps.get(d["destino"])
			if dest == null:
				continue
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
	# Traços das famílias (docs/narrativa.md, casas).
	var want := {"casa_fenwick": ["caixas_mudanca", "carrinho_bebe"], "casa_fenwick_cima": ["berco", "trocador", "colchao_chao"],
			"casa_quill": ["pilhas_cadernos", "escrivaninha_cadernos", "quadro_negro", "planta_ficus", "planta_costela"],
			"casa_dunn": ["armario_armas", "farda_cabide", "cama_cachorro", "quadro_diploma"],
			"casa_strand": ["filtro_caseiro", "mesa_cartas", "garrafas_chao"]}
	for id: String in want:
		for k: String in want[id]:
			var found := false
			for p in (maps[id] as WorldMap).pieces:
				found = found or String(p["peca"]).begins_with(k)
			assert_true(found, "%s: %s" % [id, k])
	# Documentos da água nos Strand; itens (decisões 59 e 61): no máximo um por casa.
	var docs := {}
	var items := {}
	for id: String in HOUSES:
		var n := 0
		for mid: String in [id, UPSTAIRS.get(id, "")]:
			if mid == "":
				continue
			for d in (maps[mid] as WorldMap).interactions:
				if d.has("documento"):
					docs[String(d["documento"])] = id
				if String(d.get("tipo", "")) == "item":
					n += 1
					items[id] = d
					assert_true([String(Interactions.ITEM_BANDAGE), String(Interactions.ITEM_AMMO)].has(String(d.get("item"))), "curativo ou balas")
					assert_true(int(d.get("balas", 0)) <= 3, "pouco")
		assert_true(n <= 1, id + ": no máximo um item")
	# T-104 (decisão 61): balas no Fenwick (cima), Quill e Dunn; curativo nos Strand.
	var got := {}
	for id: String in items:
		got[id] = String((items[id] as Dictionary).get("item"))
	assert_eq(got, {"casa_fenwick": "balas", "casa_strand": "curativo", "casa_quill": "balas", "casa_dunn": "balas"})
	assert_eq(docs.get("reclamacao_agua"), "casa_strand", "carta na mesa dos Strand")
	assert_eq(docs.get("resposta_agua"), "casa_strand", "resposta na cômoda dos Strand")
	assert_eq(CampaignWorld.documents_total(), 24, "documentos já contados nos textos das ruas")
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


## Ruas → Fenwick (porta destrancada; sobe e desce) → ruas → Strand (carta e resposta) → ruas → Dunn
## (balas uma vez) → ruas → Quill → ruas. Pilha de retorno vazia no fim.
func test_walk_houses_4_7() -> void:
	SaveState.delete_file(TEST_SAVE)
	SaveState.write_file(TEST_SAVE, {"version": SaveState.VERSION, "mapa": "ruas", "entrada": "posto",
			"player": {"pos": [0, 0]}, "world": {"fase": "dia"}})
	var main := _campaign()
	var world: CampaignWorld = main.get_node("Campaign")
	assert_eq(world.map_id(), "ruas")
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	_close(world)

	# Fenwick: destrancada; sobe e desce.
	main = _through_door(main, "casa_fenwick")
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "casa_fenwick")
	assert_eq(_line(world), world.interactions.lines("casa_aberta")[0])
	_close(world)
	main = _through_door(main, "casa_fenwick_cima")
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "casa_fenwick_cima")
	assert_true(world.player.position.distance_to(world.map.entry_point("escada")) < 1.0, "chega no topo da escada")
	main = _through_door(main, "casa_fenwick")
	world = main.get_node("Campaign")
	assert_true(world.map.door_at(world.player.position).is_empty(), "desce fora da porta")
	assert_eq(world.return_stack.size(), 1, "só as ruas na pilha")
	main = _through_door(main, "ruas")
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "ruas")
	assert_true(world.return_stack.is_empty())

	# Strand: carta e resposta da água.
	main = _through_door(main, "casa_strand")
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "casa_strand")
	assert_eq(_line(world), world.interactions.lines("casa_silencio")[0])
	_close(world)
	var nav := _nav_of(world.map)
	_visit(world, nav, "reclamacao_agua")
	_visit(world, nav, "resposta_agua")
	var bandages: int = world.player.bandages
	_visit(world, nav, "remedios_strand")
	assert_eq(world.player.bandages, bandages + 1, "T-104: curativo nos remédios do menino")
	assert_true(world.interactions.docs_read.has(&"reclamacao_agua"), "leu a carta")
	assert_true(world.interactions.docs_read.has(&"resposta_agua"), "leu a resposta")
	main = _through_door(main, "ruas")
	world = main.get_node("Campaign")

	# Dunn: duas balas na gaveta, uma vez só.
	main = _through_door(main, "casa_dunn")
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "casa_dunn")
	_close(world)
	nav = _nav_of(world.map)
	var reserve: int = world.player.reserve
	var r := _visit(world, nav, "gaveta_dunn")
	assert_eq(r.get("lines"), world.interactions.lines("carro_policia_balas"))
	assert_eq(world.player.reserve, reserve + 2, "duas balas")
	_visit(world, nav, "gaveta_dunn")
	assert_eq(world.player.reserve, reserve + 2, "uma vez só")
	main = _through_door(main, "ruas")
	world = main.get_node("Campaign")

	# Quill.
	main = _through_door(main, "casa_quill")
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "casa_quill")
	_close(world)
	main = _through_door(main, "ruas")
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "ruas")
	assert_true(world.return_stack.is_empty())
	assert_true(world.player.position.distance_to(world.map.entry_point("casa_quill")) < 24.0, "volta na frente da Quill")
	assert_eq(world.player.reserve, reserve + 2, "inventário viajou")
	assert_true(world.interactions.docs_read.has(&"resposta_agua"), "documentos viajaram")
	_free(main)
	SaveState.delete_file(TEST_SAVE)
