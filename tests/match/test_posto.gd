extends "res://tests/test_case.gd"
## Mapas do M5 (T-086, decisões 44 e 50, roteiro 7.4): entrada de Ashford, loja do posto e sala do
## gerente (dados, portas, textos, inimigo, alcance andando), a saída da floresta levando à entrada
## e o percurso floresta → entrada → loja → gerente → loja → fundos → ruas (T-096). O combate
## com o homem ferido é do AG01 (T-085): aqui o ferido já vem derrotado no save e os inimigos não
## são montados (sem add_foes).

const TEST_SAVE := "user://test_t086.save"
const MAPS := ["entrada_ashford", "posto_loja", "posto_gerente"]


func _run_for(flow: PrologueFlow, seconds: float, dt := 0.05) -> void:
	for i in int(ceil(seconds / dt)):
		flow.tick(dt)


## CAMPANHA fora da árvore com os passos do _ready (como em test_forest.gd).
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


## Anda até a porta para dest, pisa nela e abre a cena do outro lado (já clareada).
func _through_door(main: Node, dest: String) -> Node:
	var world: CampaignWorld = main.get_node("Campaign")
	var door := {}
	for d: Dictionary in world.map.doors:
		if d["destino"] == dest:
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


func test_posto_maps_data() -> void:
	var kit := IsoKit.load_file()
	var inter := Interactions.load_file()
	CampaignWorld.add_texts(inter, CampaignWorld.TEXTS_FMT % "posto")
	var maps := {}
	for id: String in MAPS:
		var m := WorldMap.load_file(WorldMap.path_for(id), kit)
		maps[id] = m
		assert_true(m.errors.is_empty(), "%s sem erros: %s" % [id, m.errors])
		assert_eq(m.phase, "dia", id + ": 15h, dia")
		assert_eq(m.texts, "posto", id + ": textos do posto")
		assert_false(m.roof_hides, id + ": prédios fechados")
		assert_eq(m.interior, id != "entrada_ashford", id + ": interior")
		assert_true(m.pieces.size() > 40 and m.decals.size() >= 2, id + ": detalhado")
		# Textos ligados: toda fala e documento existe em posto_pt_BR.json.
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
	var entrada: WorldMap = maps["entrada_ashford"]
	assert_true(entrada.world_rect.size.x >= 80 * 16, "rua comprida")
	assert_eq(entrada.entry_line("estrada"), "entrada_ashford")
	var kinds := {}
	for p in entrada.pieces:
		for k in ["carro_", "barreira_", "cavalete_", "placa_bem_vindo", "mala", "ilha_bombas", "cobertura_posto", "telhado_manutencao", "parede_loja_ext"]:
			if String(p["peca"]).begins_with(k):
				kinds[k] = true
	assert_eq(kinds.size(), 9, "rua, casas e posto: %s" % [kinds.keys()])
	assert_true(entrada.buildings.size() >= 4, "casas e loja fechadas")
	# Portas: ida e volta coerentes (cada destino tem a entrada pedida).
	for id: String in MAPS:
		for d: Dictionary in (maps[id] as WorldMap).doors:
			var dest: WorldMap = maps.get(d["destino"])
			assert_not_null(dest, "%s: destino %s" % [id, d["destino"]])
			if dest:
				assert_true(dest.entries.has(d["entrada"]), "%s → %s: entrada %s" % [id, d["destino"], d["entrada"]])
				assert_true(dest.door_at(dest.entry_point(d["entrada"])).is_empty(), "chega fora da porta")
	# Loja: curativo na gaveta, fundos = saída para as ruas (T-096), homem ferido no fundo.
	var loja: WorldMap = maps["posto_loja"]
	var by_id := {}
	for d in loja.interactions:
		by_id[String(d["id"])] = d
	assert_eq(by_id["gaveta_caixa"].get("tipo"), "item")
	assert_eq(by_id["gaveta_caixa"].get("item"), String(Interactions.ITEM_BANDAGE))
	assert_eq(by_id["porta_fundos"].get("tipo"), "trilha")
	assert_eq(by_id["porta_fundos"].get("fala"), "placa:posto.fundos+fim_trecho", "placa Saída e a fala")
	assert_eq([by_id["porta_fundos"].get("destino"), by_id["porta_fundos"].get("entrada")], ["ruas", "posto"], "T-096: fundos → ruas")
	var foes: Array = JSON.parse_string(FileAccess.get_file_as_string(WorldMap.path_for("posto_loja"))).get("inimigos", [])
	assert_eq(foes.size(), 1, "só o ferido no M5")
	var f: Dictionary = foes[0]
	assert_eq([f.get("id"), f.get("tipo")], ["ferido", "ferido"])
	assert_eq(loja.room_at(_center(f["celula"])), "salao", "no fundo do salão")
	assert_true(WorldMap.DIR_NAMES.has(String(f.get("dir", ""))))
	var blood := 0
	for d in loja.decals:
		blood += 1 if d["peca"] == "decal_sangue" else 0
	assert_true(blood >= 3, "rastro de sangue")
	# Gerência: rádio oficial com a fala de depois e o registro de entregas.
	var ger: WorldMap = maps["posto_gerente"]
	var radio := {}
	for d in ger.interactions:
		if d["id"] == "radio_oficial":
			radio = d
	assert_eq(radio.get("fala_depois"), "radio_depois")
	assert_eq(ger.entry_line("porta"), "sala_gerente")
	# Alcance andando: de cada entrada, todas as interações, portas e o ferido.
	for id: String in MAPS:
		var m: WorldMap = maps[id]
		var nav := _nav_of(m)
		var goals: Array = []
		for d in m.interactions:
			goals.append(_center(d["celula"]))
		for d: Dictionary in m.doors:
			goals.append(_center([d["cell"].x, d["cell"].y]))
		if id == "posto_loja":
			goals.append(_center(f["celula"]))
		for e: String in m.entries:
			for g: Vector2 in goals:
				assert_true(_stand(nav, g, m.entry_point(e)) != Vector2.INF, "%s: de %s chega em %s" % [id, e, g / 16.0])


func test_forest_exit_leads_to_ashford() -> void:
	var m := WorldMap.load_file(WorldMap.path_for("floresta"))
	var exit := {}
	for d in m.interactions:
		if d["id"] == ForestEvents.END_INTERACTION:
			exit = d
	assert_eq(exit.get("destino"), "entrada_ashford")
	assert_eq(exit.get("entrada"), "estrada")


func test_documents_total() -> void:
	assert_eq(CampaignWorld.documents_total(), 24, "prólogo 4 + floresta 3 + posto 3 + ruas 6 (T-096) + centro 8 (T-134)")


## Floresta (estrada de serviço) → entrada → loja → gerente → loja → fundos → ruas (T-096).
func test_walk_forest_to_back_door() -> void:
	SaveState.delete_file(TEST_SAVE)
	SaveState.write_file(TEST_SAVE, {"version": SaveState.VERSION, "mapa": "floresta", "entrada": "trilha",
			"player": {"pos": [0, 0]}, "world": {"fase": "dia", "docs_read": ["aviso_agua"],
			"mapas": {"posto_loja": {"inimigos": {"ferido": "morto"}}}}})
	var main := _campaign()
	var world: CampaignWorld = main.get_node("Campaign")
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	_close(world)
	# Fim da estrada de serviço (gatilhos da floresta): "fim_trecho" e a viagem para Ashford.
	world.player.position = ForestEvents.cell_center(world.map, world.map.marks["estrada_servico"])
	world.events.tick(0.05)
	_close(world)
	world.player.position = ForestEvents.cell_center(world.map, world.map.marks["fim"])
	world.events.tick(0.05)
	assert_eq(_line(world), world.interactions.lines("fim_trecho")[0])
	_close(world)
	_run_for(world.flow, PrologueFlow.FADE_S + 0.2)
	assert_eq(world.flow.step, PrologueFlow.Step.TRAVEL_DARK, "viagem, não o fim")
	var pending := CampaignWorld.pending.duplicate(true)
	assert_eq([pending.get("mapa"), pending.get("entrada")], ["entrada_ashford", "estrada"])
	assert_eq(SaveState.read_file(TEST_SAVE).get("mapa"), "entrada_ashford", "save já na entrada")
	_free(main)

	# Entrada de Ashford: chega na rua com a fala, de dia; documento da barreira e falas da rua.
	main = _campaign(pending)
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "entrada_ashford")
	assert_eq(world.phase, CampaignWorld.PHASE_DAY)
	assert_true(world.fog.visible, "neblina")
	assert_true(world.player.position.distance_to(world.map.entry_point("estrada")) < 1.0)
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	assert_eq(_line(world), world.interactions.lines("entrada_ashford")[0])
	_close(world)
	var nav := _nav_of(world.map)
	for id in ["carros_abandonados", "malas", "barreira_tombada", "aviso_evacuacao", "cidade_vazia", "placa_posto"]:
		_visit(world, nav, id)
	assert_true(world.interactions.docs_read.has(&"aviso_evacuacao"))
	assert_eq(world.ui.reading.docs_total, 24, "DOCUMENTOS n/24 (centro T-134)")
	main = _through_door(main, "posto_loja")
	world = main.get_node("Campaign")

	# Loja: chega pela porta da rua; café morno, bilhete, gaveta com o curativo (uma vez).
	assert_eq(world.map_id(), "posto_loja")
	assert_true(world.map.interior)
	assert_eq(_line(world), world.interactions.lines("loja_aberta")[0])
	_close(world)
	var saved_foes: Variant = SaveState.read_file(TEST_SAVE)["world"]["mapas"]["posto_loja"].get("inimigos")
	assert_eq(saved_foes, {"ferido": "morto"}, "ferido derrotado (teste) no save da loja")
	nav = _nav_of(world.map)
	_visit(world, nav, "sinais_recentes")
	_visit(world, nav, "bilhete_funcionario")
	var bandages := world.player.bandages
	var r := _visit(world, nav, "gaveta_caixa")
	assert_eq(r.get("lines"), world.interactions.lines("gaveta_caixa"))
	assert_eq(world.player.bandages, bandages + 1, "pegou o curativo")
	r = _visit(world, nav, "gaveta_caixa")
	assert_eq(r.get("lines"), world.interactions.lines("gaveta_vazia"))
	assert_eq(world.player.bandages, bandages + 1, "só um")
	main = _through_door(main, "posto_gerente")
	world = main.get_node("Campaign")

	# Gerência: rádio oficial interrompido, depois a outra fala; registro de entregas.
	assert_eq(world.map_id(), "posto_gerente")
	assert_eq(_line(world), world.interactions.lines("sala_gerente")[0])
	_close(world)
	nav = _nav_of(world.map)
	r = _visit(world, nav, "radio_oficial")
	assert_eq(r.get("lines"), world.interactions.lines("radio_oficial"))
	r = _visit(world, nav, "radio_oficial")
	assert_eq(r.get("lines"), world.interactions.lines("radio_depois"))
	_visit(world, nav, "registro_entregas")
	assert_eq(world.return_stack.size(), 2, "rua e loja na pilha")
	main = _through_door(main, "posto_loja")
	world = main.get_node("Campaign")

	# De volta à loja (na porta da gerência), com o estado; sai pelos fundos para as ruas (T-096).
	assert_eq(world.map_id(), "posto_loja")
	assert_true(world.player.position.distance_to(world.map.entry_point("gerente")) < 1.0)
	assert_true(_by_id(world, "gaveta_caixa").used, "estado da loja")
	assert_eq(world.player.bandages, bandages + 1)
	assert_eq(world.interactions.docs_read.size(), 4, "aviso_agua + 3 do posto")
	nav = _nav_of(world.map)
	r = _visit(world, nav, "porta_fundos")
	assert_eq(r.get("event"), &"trail")
	assert_eq(r.get("lines"), world.interactions.lines("placa:posto.fundos+fim_trecho"))
	_run_for(world.flow, 0.1 + PrologueFlow.FADE_S + 0.2)
	assert_eq(world.flow.step, PrologueFlow.Step.TRAVEL_DARK, "viagem para as ruas, sem tela de fim")
	pending = CampaignWorld.pending.duplicate(true)
	assert_eq([pending.get("mapa"), pending.get("entrada")], ["ruas", "posto"])
	assert_eq(SaveState.read_file(TEST_SAVE).get("mapa"), "ruas", "save já nas ruas")
	_free(main)

	# Ruas (T-096): chega no oeste da Rua das Tílias, fim de tarde, com a fala; pega a pistola.
	main = _campaign(pending)
	world = main.get_node("Campaign")
	assert_eq(world.map_id(), "ruas")
	assert_eq(world.phase, CampaignWorld.PHASE_DAY)
	assert_eq(world.ambient_name(), "fim_tarde", "luz de fim de tarde")
	assert_true(world.player.position.distance_to(world.map.entry_point("posto")) < 1.0)
	_run_for(world.flow, PrologueFlow.FADE_S + 0.1)
	assert_eq(_line(world), world.interactions.lines("ruas_entrada")[0])
	_close(world)
	assert_eq(world.player.bandages, bandages + 1, "inventário viajou")
	nav = _nav_of(world.map)
	r = _visit(world, nav, "carro_policia")
	assert_eq(r.get("lines"), world.interactions.lines("carro_policia_ver+carro_policia_pistola+carro_policia_balas"))
	assert_true((world.player.weapons as Array).has(Interactions.WEAPON_PISTOL), "pistola")
	assert_eq(world.player.equipped, Interactions.WEAPON_PISTOL, "na mão")
	assert_eq(world.player.mag + world.player.reserve, Interactions.PISTOL_AMMO, "7 balas")
	_visit(world, nav, "prancheta_viatura")
	assert_eq(world.interactions.docs_read.size(), 5, "+ prancheta")
	_free(main)
	SaveState.delete_file(TEST_SAVE)


## T-089: "placas" dos textos (posto e floresta) lidas como fala curta ("placa:<textos>.<placa>"),
## "+" junta placa e fala; toda placa dos dois arquivos está ligada a uma interação dos mapas.
func test_signs_read_as_lines() -> void:
	var inter := Interactions.load_file()
	assert_eq(inter.lines("placa:posto.entrada"), ["Ashford — Bem-vindos"] as Array[String])
	var both := inter.lines("placa:posto.posto+posto_avistar")
	assert_eq(both.size(), 1, "sem os textos do posto, só a placa")
	CampaignWorld.add_texts(inter, CampaignWorld.TEXTS_FMT % "posto")
	both = inter.lines("placa:posto.posto+posto_avistar")
	assert_eq(both, ["Posto Serra Norte — 24 horas", inter.lines("posto_avistar")[0]] as Array[String])
	for bad in ["placa:posto.nao_existe", "placa:nao_existe.entrada", "placa:", "placa:posto", ""]:
		assert_true(inter.lines(bad).is_empty(), "vazio: " + bad)
	var keys := {"posto": ["entrada_ashford", "posto_loja", "posto_gerente"], "floresta": ["floresta"]}
	for textos: String in keys:
		var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CampaignWorld.TEXTS_FMT % textos))
		var used := {}
		for id: String in keys[textos]:
			for d in WorldMap.load_file(WorldMap.path_for(id)).interactions:
				for k in String(d.get("fala", "")).split("+", false):
					if k.begins_with(Interactions.SIGN_PREFIX):
						assert_true(inter.sign_text(k) != "", "%s: placa %s" % [id, k])
						used[k.trim_prefix(Interactions.SIGN_PREFIX + textos + ".")] = true
		for placa: String in parsed.get("placas", {}):
			assert_true(used.has(placa), "%s: placa %s ligada" % [textos, placa])
