extends "res://tests/test_case.gd"
## Mapa das primeiras ruas do M6 (T-096; decisões 52, 56, 57, 58; roteiro 7.5): Bairro Vale Norte
## (dados, peças, textos e placas, 7 casas e a igreja com portas para os interiores futuros, viatura
## com a pistola antes do 1º grupo, ~10 comuns, alcance andando e caminhos que contornam os
## infectados) e a ligação com os fundos do posto. O percurso andando posto → ruas → pistola está
## em test_posto.gd.

const ID := "ruas"
const FAMILIES := ["aldin", "holm", "varga", "fenwick", "quill", "dunn", "strand"]
const STYLES := ["casa_azul", "casa_tijolo", "casa_branca", "casa_chale", "casa_reboco", "casa_verde", "casa_velha"]
const STREET_DOCS := ["aviso_bairro", "prancheta_viatura", "bilhete_igreja"]
## T-097: casas em que se entra pelos fundos (família -> id da porta).
const BACK_DOORS := {"varga": "porta_varga_fundos"}
## Raio (células) da área em volta de cada infectado que o caminho que contorna evita.
const AVOID_CELLS := 2.5


func _map() -> WorldMap:
	return WorldMap.load_file(WorldMap.path_for(ID), IsoKit.load_file())


func _raw() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(WorldMap.path_for(ID)))


func _center(c: Variant) -> Vector2:
	return (Vector2(float(c[0]), float(c[1])) + Vector2(0.5, 0.5)) * 16.0


func _nav(m: WorldMap, extra: Array[Rect2] = []) -> NavGrid:
	var rs := m.solid_rects()
	rs.append_array(extra)
	return CampaignWorld.build_fast_nav(m.world_rect, rs, Player.RADIUS + 0.5)


func _reaches(nav: NavGrid, from: Vector2, to: Vector2) -> bool:
	if nav._blocked(to):
		return false
	var path := nav.path(from, to)
	return nav.clear(from, to) or (path.size() > 0 and path[-1].distance_to(to) < 1.0)


## Ponto livre ao lado do alvo (até 22 px), alcançável de from.
func _stand(nav: NavGrid, p: Vector2, from: Vector2) -> Vector2:
	for r in [0.0, 8.0, 10.0, 12.0, 14.0, 16.0, 18.0, 20.0, 22.0]:
		for k in 16:
			var c: Vector2 = p + Vector2.from_angle(TAU * k / 16.0) * r
			if _reaches(nav, from, c):
				return c
	return Vector2.INF


func _path_len(nav: NavGrid, from: Vector2, to: Vector2) -> float:
	var path := nav.path(from, to)
	var total := 0.0
	var prev := from
	for q: Vector2 in path:
		total += prev.distance_to(q)
		prev = q
	return total


func _by_id(m: WorldMap) -> Dictionary:
	var out := {}
	for d in m.interactions:
		out[String(d["id"])] = d
	for d: Dictionary in m.doors:
		out[String(d["id"])] = d
	return out


func test_ruas_map_data() -> void:
	var m := _map()
	assert_true(m.errors.is_empty(), "sem erros: %s" % [m.errors])
	assert_eq(m.phase, "dia", "17h–19h: fase dia")
	assert_eq(m.texts, "ruas")
	assert_false(m.interior)
	assert_false(m.roof_hides, "casas fechadas por fora (decisão 44)")
	assert_eq(String(m.light_profiles.get("dia", "")), "fim_tarde")
	var amb: Dictionary = LightConfig.get_default()["ambiente"]
	assert_true(amb.has("fim_tarde"), "perfil de luz fim_tarde em data/luz.json")
	var c := LightConfig.ambient_profile(LightConfig.get_default(), "fim_tarde")
	assert_true(c.r > c.b and c.v < LightConfig.ambient_profile(LightConfig.get_default(), "dia_neblina").v, "quente e mais escuro que o dia")
	assert_true(m.world_rect.size.x >= 120 * 16 and m.world_rect.size.y >= 80 * 16, "mapa grande (5 quadras)")
	assert_true(m.pieces.size() > 600 and m.decals.size() >= 15, "detalhado")
	# Peças: 7 estilos de casa, igreja, viatura, carros, barricadas e as 5 placas de rua.
	var kinds := {}
	for p in m.pieces:
		var n := String(p["peca"])
		for k in STYLES:
			if n == "canto_%s_ext" % k:
				kinds[k] = true
		for k in ["torre_igreja", "parede_igreja_ext_porta_dupla_aberta", "carro_policia_aberto", "barreira_concreto",
				"cavalete_policia", "placa_rua_tilias", "placa_rua_moinho", "placa_rua_igreja", "placa_travessa_fonte",
				"placa_rua_alta", "varal_uniforme", "casinha_cachorro", "balanco", "cadeira_balanco", "galoes_agua"]:
			if n.begins_with(k):
				kinds[k] = true
		if n.begins_with("carro_") and not n.begins_with("carro_policia"):
			kinds["carros"] = int(kinds.get("carros", 0)) + 1
	assert_eq(kinds.size(), STYLES.size() + 16, "casas, igreja, viatura, rua e pátios: %s" % [kinds.keys()])
	assert_true(int(kinds.get("carros", 0)) >= 6, "carros abandonados")
	assert_eq(m.buildings.size(), 8, "7 casas e a igreja")
	for f: String in FAMILIES:
		assert_true(m.buildings.has("casa_" + f), "prédio casa_" + f)
		assert_true(m.marks.has("casa_" + f), "marco casa_" + f)
	for k in ["entrada", "viatura", "grupo", "igreja"]:
		assert_true(m.marks.has(k), "marco " + k)


## Textos: toda fala, documento e placa existe em ruas_pt_BR.json; toda placa está ligada; os
## documentos da rua estão no mapa.
func test_ruas_texts() -> void:
	var m := _map()
	var inter := Interactions.load_file()
	CampaignWorld.add_texts(inter, CampaignWorld.TEXTS_FMT % "ruas")
	var used := {}
	var docs := {}
	for d in m.interactions:
		for k in ["fala", "fala_depois"]:
			if d.has(k):
				assert_false(inter.lines(String(d[k])).is_empty(), "fala %s" % d[k])
				for part in String(d[k]).split("+", false):
					if part.begins_with(Interactions.SIGN_PREFIX):
						assert_true(inter.sign_text(part) != "", "placa " + part)
						used[part.trim_prefix(Interactions.SIGN_PREFIX + "ruas.")] = true
		if d.has("documento"):
			assert_true(inter.documents.has(String(d["documento"])), "documento %s" % d["documento"])
			docs[String(d["documento"])] = true
	for e: String in m.entries:
		var l := m.entry_line(e)
		if l != "":
			assert_false(inter.lines(l).is_empty(), "fala de chegada " + l)
	assert_eq(m.entry_line("posto"), "ruas_entrada")
	var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CampaignWorld.TEXTS_FMT % "ruas"))
	for placa: String in parsed.get("placas", {}):
		assert_true(used.has(placa), "placa %s ligada" % placa)
	for doc: String in STREET_DOCS:
		assert_true(docs.has(doc), "documento na rua: " + doc)


## Portas das 7 casas e da igreja: trancadas (fala) até o interior existir, com o destino
## guardado; ou já porta de verdade. A volta de cada interior tem entrada nas ruas, fora da porta.
## T-097: os Varga (barricada) entram pelos fundos; a porta da frente fica pregada (fala).
func test_ruas_doors() -> void:
	var m := _map()
	var by := _by_id(m)
	var locked_lines := ["casa_silencio", "casa_barricada", "igreja_ver"]
	for f: String in FAMILIES + ["igreja"]:
		var dest := ("casa_" + f) if f != "igreja" else "igreja"
		var d: Dictionary = by.get("porta_" + f, {})
		assert_false(d.is_empty(), "porta de " + f)
		if FileAccess.file_exists(WorldMap.path_for(dest)):
			if BACK_DOORS.has(f):
				assert_eq([d.get("tipo"), d.get("fala")], ["fala", "casa_barricada"], "frente pregada: " + f)
				d = by.get(BACK_DOORS[f], {})
			assert_eq(d.get("destino"), dest, "porta ligada: " + f)
			assert_eq(d.get("entrada"), "porta", "entrada do interior: " + f)
		else:
			assert_eq(d.get("tipo"), "fala", "trancada: " + f)
			assert_eq(d.get("interior"), dest, "destino guardado: " + f)
			assert_true(locked_lines.has(String(d.get("fala"))), "fala de porta: " + f)
		assert_true(m.entries.has(dest), "volta de %s nas ruas" % dest)
		assert_true(m.door_at(m.entry_point(dest)).is_empty(), "chega fora da porta: " + dest)
	assert_eq(String(by["porta_varga"].get("fala", "")), "casa_barricada", "Varga: barricada")
	# Fundos do posto levam às ruas (sem o fim provisório do M5).
	var loja := WorldMap.load_file(WorldMap.path_for("posto_loja"))
	var back := {}
	for d in loja.interactions:
		if d["id"] == "porta_fundos":
			back = d
	assert_eq([back.get("tipo"), back.get("destino"), back.get("entrada")], ["trilha", ID, "posto"])
	assert_true(m.entries.has("posto"))


## Viatura (Unidade 4): pistola com o padrão de 7 balas, falas da T-093, prancheta; fica antes do
## 1º grupo (mais perto da chegada, andando, que qualquer infectado). ~10 comuns válidos.
func test_ruas_pistol_and_foes() -> void:
	var m := _map()
	var by := _by_id(m)
	var car: Dictionary = by.get("carro_policia", {})
	assert_eq([car.get("tipo"), car.get("item")], ["item", String(Interactions.ITEM_PISTOL)])
	assert_false(car.has("balas"), "padrão: PISTOL_AMMO")
	assert_eq(Interactions.PISTOL_AMMO, 7, "decisão 57")
	assert_eq(car.get("fala"), "carro_policia_ver+carro_policia_pistola+carro_policia_balas")
	assert_eq(by["prancheta_viatura"].get("documento"), "prancheta_viatura")
	var foes: Array = _raw().get("inimigos", [])
	assert_true(foes.size() >= 9 and foes.size() <= 12, "~10 comuns: %d" % foes.size())
	var ids := {}
	var states := {}
	var nav := _nav(m)
	var start := m.entry_point("posto")
	var car_len := _path_len(nav, start, _stand(nav, _center(car["celula"]), start))
	for f: Dictionary in foes:
		assert_eq(f.get("tipo"), "comum")
		assert_false(ids.has(f["id"]), "id único " + String(f["id"]))
		ids[f["id"]] = true
		assert_true(CampaignEnemies.REST_STATES.has(String(f.get("estado", ""))), "estado " + String(f["id"]))
		states[String(f["estado"])] = true
		assert_true(WorldMap.DIR_NAMES.has(String(f.get("dir", ""))), "dir " + String(f["id"]))
		var p := _center(f["celula"])
		assert_false(nav._blocked(p), "em chão livre: " + String(f["id"]))
		assert_true(_reaches(nav, start, p), "alcançável: " + String(f["id"]))
		assert_true(_path_len(nav, start, p) > car_len, "viatura antes de " + String(f["id"]))
	assert_eq(states.size(), 2, "vagando e parados")
	var group := 0
	for f: Dictionary in foes:
		if _center(f["celula"]).distance_to(_center(m.marks["grupo"])) < 6 * 16.0:
			group += 1
	assert_true(group >= 3, "1º grupo no cruzamento")


## Alcance andando da chegada: todas as interações e portas; e, evitando a área em volta de cada
## infectado, ainda chega na viatura, na igreja e em todas as casas (dá para contornar).
func test_ruas_reach_and_bypass() -> void:
	var m := _map()
	var nav := _nav(m)
	var start := m.entry_point("posto")
	for d in m.interactions:
		assert_true(_stand(nav, _center(d["celula"]), start) != Vector2.INF, "chega em %s" % d["id"])
	for d: Dictionary in m.doors:
		assert_true(_stand(nav, _center([d["cell"].x, d["cell"].y]), start) != Vector2.INF, "chega na porta " + String(d["id"]))
	var avoid: Array[Rect2] = []
	for f: Dictionary in _raw().get("inimigos", []):
		var p := _center(f["celula"])
		var r := AVOID_CELLS * 16.0
		avoid.append(Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0))
	var safe := _nav(m, avoid)
	var by := _by_id(m)
	for id in ["carro_policia", "porta_igreja", "bilhete_igreja"] + FAMILIES.map(func(f): return BACK_DOORS.get(f, "porta_" + f)):
		var c: Variant = by[id]["celula"] if by[id].has("celula") else [by[id]["cell"].x, by[id]["cell"].y]
		assert_true(_stand(safe, _center(c), start) != Vector2.INF, "contorna os infectados até " + id)


## T-104 (decisão 61): recursos do Ato I somando todos os mapas = meta de combate_ato1.json
## "supply_act1" (36 balas, 3 curativos, 1 kit). Nas ruas, nada antes do 1º grupo além da
## pistola: todo outro item fica mais longe da chegada, andando, que a viatura.
func test_ruas_supply_act1() -> void:
	var ammo := 0
	var bandages := 0
	var kits := 0
	var dir := DirAccess.open(WorldMap.DIR)
	for f: String in dir.get_files():
		if not f.ends_with(".json") or f.begins_with("teste_"):
			continue
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WorldMap.DIR + f))
		for d: Dictionary in raw.get("interacoes", []):
			if String(d.get("tipo", "")) != "item":
				continue
			match String(d.get("item", "")):
				"pistola":
					ammo += int(d.get("balas", Interactions.PISTOL_AMMO))
				"balas":
					ammo += int(d.get("balas", Interactions.AMMO_PICKUP))
				"curativo":
					bandages += 1
				"kit":
					kits += 1
	var supply: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/combate_ato1.json"))["supply_act1"]
	assert_eq(ammo, int(supply["ammo"]), "balas no Ato I")
	assert_eq(bandages, int(supply["bandage"]), "curativos no Ato I")
	assert_eq(kits, int(supply["medkit"]), "kits no Ato I")
	var m := _map()
	var nav := _nav(m)
	var start := m.entry_point("posto")
	var by := _by_id(m)
	var car_len := _path_len(nav, start, _stand(nav, _center(by["carro_policia"]["celula"]), start))
	var n := 0
	for d in m.interactions:
		if String(d.get("tipo", "")) != "item" or d["id"] == "carro_policia":
			continue
		n += 1
		var p := _stand(nav, _center(d["celula"]), start)
		assert_true(_path_len(nav, start, p) > car_len, "depois da viatura: " + String(d["id"]))
	assert_true(n >= 3, "pátios com munição (%d)" % n)
