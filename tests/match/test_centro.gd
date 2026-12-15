extends "res://tests/test_case.gd"
## Mapa do centro do M9 (T-134; decisões 71–74; textos da T-131): dados, textos e placas, portas dos 5
## estabelecimentos e da delegacia (trancadas até os interiores existirem), ligação com as ruas do M6,
## ~15 comuns com caminhos que contornam e espaço para chegar por trás (golpe de surpresa, decisão 74).

const ID := "centro"
const SHOPS := {"lareira": "lareira_ver", "lanchonete_relogio": "relogio_lanchonete_ver", "padaria": "padaria_ver",
		"mercearia": "mercearia_ver", "ferragens": "ferragens_ver"}
const STREET_DOCS := ["aviso_lareira", "aviso_vigilancia", "jornal_praca"]
const AVOID_CELLS := 2.5
## Distância (células) atrás de um parado onde o jogador precisa poder chegar.
const BEHIND_CELLS := 2.0


func _map(id := ID) -> WorldMap:
	return WorldMap.load_file(WorldMap.path_for(id), IsoKit.load_file())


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


func _stand(nav: NavGrid, p: Vector2, from: Vector2) -> Vector2:
	for r in [0.0, 8.0, 10.0, 12.0, 14.0, 16.0, 18.0, 20.0, 22.0]:
		for k in 16:
			var c: Vector2 = p + Vector2.from_angle(TAU * k / 16.0) * r
			if _reaches(nav, from, c):
				return c
	return Vector2.INF


func _by_id(m: WorldMap) -> Dictionary:
	var out := {}
	for d in m.interactions:
		out[String(d["id"])] = d
	for d: Dictionary in m.doors:
		out[String(d["id"])] = d
	return out


func _cell_of(d: Dictionary) -> Variant:
	return d["celula"] if d.has("celula") else [d["cell"].x, d["cell"].y]


func _avoid(skip := "") -> Array[Rect2]:
	var out: Array[Rect2] = []
	for f: Dictionary in _raw().get("inimigos", []):
		if String(f["id"]) == skip:
			continue
		var p := _center(f["celula"])
		var r := AVOID_CELLS * 16.0
		out.append(Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0))
	return out


func test_centro_map_data() -> void:
	var m := _map()
	assert_true(m.errors.is_empty(), "sem erros: %s" % [m.errors])
	assert_eq(m.phase, "dia", "só de dia (decisão 72)")
	assert_eq(m.texts, "centro")
	assert_false(m.interior)
	assert_false(m.roof_hides, "prédios fechados por fora")
	assert_eq(String(m.light_profiles.get("dia", "")), "dia")
	assert_true(m.world_rect.size.x >= 110 * 16 and m.world_rect.size.y >= 90 * 16, "mapa grande")
	assert_true(m.pieces.size() > 600 and m.decals.size() >= 15, "detalhado")
	var cars := 0
	var kinds := {}
	for p in m.pieces:
		var n := String(p["peca"])
		if n.begins_with("carro_") and not n.begins_with("carro_policia"):
			cars += 1
		for k in ["carro_policia", "barreira_concreto", "cavalete_policia", "parede_manutencao_ext_porta_cadeado",
				"letreiro_lanchonete_relogio", "mala", "carrinho_bebe", "placa_agua", "ponto_onibus", "onibus_x",
				"relogio_praca", "chafariz", "semaforo", "banca_jornal", "toldo_"]:
			if n.begins_with(k):
				kinds[k] = true
	assert_eq(kinds.size(), 15, "delegacia, barricadas, praça e placas: %s" % [kinds.keys()])
	assert_true(cars >= 8, "carros abandonados")
	# T-135: arte da T-133 no lugar das peças provisórias (fachadas, calçamentos e placas do centro).
	var names := {}
	for p in m.pieces:
		names[String(p["peca"])] = true
	for s: String in SHOPS:
		assert_true(names.has("parede_%s_ext_porta_x" % s) or names.has("parede_%s_ext_porta_arrombada_x" % s),
				"fachada nova: " + s)
		assert_true(names.has("letreiro_%s_x" % s), "letreiro: " + s)
	for n in ["placa_rua_mercado_y", "placa_avenida_central_x", "placa_rua_pedras_x", "placa_travessa_correio_y",
			"placa_praca_relogio_x", "placa_delegacia_x", "placa_embarque_x", "banco_praca_jornal_x"]:
		assert_true(names.has(n), "peça do centro: " + n)
	for n in ["placa_velocidade_x", "placa_velocidade_y", "placa_evacuacao_x", "banco_adro_x", "letreiro_lanchonete_x",
			"canto_casa_tijolo_ext", "canto_casa_reboco_ext", "canto_casa_velha_ext", "canto_lanchonete_ext"]:
		assert_false(names.has(n), "sem peça provisória: " + n)
	var floors := {}
	for a: Dictionary in _raw()["chao"]:
		for n in a.get("pecas", [a.get("peca", "")]):
			floors[String(n)] = true
	for n in ["chao_calcada_centro", "chao_praca", "chao_paralelepipedo"]:
		assert_true(floors.has(n), "calçamento do centro: " + n)
	assert_false(floors.has("chao_adro"), "sem o piso provisório da praça")
	assert_eq(m.buildings.size(), 8, "5 estabelecimentos, delegacia, correio e loja fechada")
	for s: String in SHOPS:
		assert_true(m.buildings.has("loja_" + s), "prédio loja_" + s)
		assert_true(m.marks.has("loja_" + s), "marco loja_" + s)
	for k in ["entrada", "praca", "relogio", "delegacia", "onibus"]:
		assert_true(m.marks.has(k), "marco " + k)


## Textos: toda fala, documento e placa existe em centro_pt_BR.json; toda placa está ligada; os
## documentos que ficam na rua estão no mapa; nenhum item (recursos do Ato I intactos).
func test_centro_texts() -> void:
	var m := _map()
	var inter := Interactions.load_file()
	CampaignWorld.add_texts(inter, CampaignWorld.TEXTS_FMT % "centro")
	var used := {}
	var docs := {}
	for d in m.interactions:
		assert_true(String(d["tipo"]) != "item", "sem itens no centro: " + String(d["id"]))
		for k in ["fala", "fala_depois"]:
			if d.has(k):
				assert_false(inter.lines(String(d[k])).is_empty(), "fala %s" % d[k])
				for part in String(d[k]).split("+", false):
					if part.begins_with(Interactions.SIGN_PREFIX + "centro."):
						used[part.trim_prefix(Interactions.SIGN_PREFIX + "centro.")] = true
		if d.has("documento"):
			assert_true(inter.documents.has(String(d["documento"])), "documento %s" % d["documento"])
			docs[String(d["documento"])] = true
	var arrive := m.entry_line("ruas")
	assert_eq(inter.lines(arrive).size(), 5, "placa, chegada e infectados de dia")
	for part in arrive.split("+", false):
		if part.begins_with(Interactions.SIGN_PREFIX + "centro."):
			used[part.trim_prefix(Interactions.SIGN_PREFIX + "centro.")] = true
	var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CampaignWorld.TEXTS_FMT % "centro"))
	for placa: String in parsed.get("placas", {}):
		assert_true(used.has(placa), "placa %s ligada" % placa)
	for doc: String in STREET_DOCS:
		assert_true(docs.has(doc), "documento na rua: " + doc)
	assert_eq(CampaignWorld.documents_total(), 24, "16 do Ato I + 8 do centro (T-131; 5 nos interiores, T-135)")


## Portas dos 5 estabelecimentos e da delegacia: trancadas (fala) até o interior existir, com o destino
## guardado; ou já porta de verdade. A volta de cada interior tem entrada no centro, fora da porta.
func test_centro_doors() -> void:
	var m := _map()
	var by := _by_id(m)
	var all := SHOPS.duplicate()
	all["delegacia"] = "delegacia_trancada"  # T-135: a chave é da T-137
	for s: String in all:
		var d: Dictionary = by.get("porta_" + s, {})
		assert_false(d.is_empty(), "porta de " + s)
		if FileAccess.file_exists(WorldMap.path_for(s)):
			assert_eq([d.get("destino"), d.get("entrada")], [s, "porta"], "porta ligada: " + s)
		else:
			assert_eq([d.get("tipo"), d.get("interior"), d.get("fala")], ["fala", s, all[s]], "trancada: " + s)
		assert_true(m.entries.has(s), "volta de %s no centro" % s)
		assert_true(m.door_at(m.entry_point(s)).is_empty(), "chega fora da porta: " + s)
	assert_eq(m.entry_dir("delegacia"), WorldMap.DIR_NAMES.find("e"), "delegacia de frente para a avenida")


## Ligação: fim da Rua Alta (ruas do M6) ↔ topo da Rua do Mercado (centro), nos dois sentidos.
func test_centro_link_ruas() -> void:
	var m := _map()
	var ruas := _map("ruas")
	var go: Dictionary = _by_id(ruas).get("saida_centro", {})
	assert_eq([go.get("tipo"), go.get("destino"), go.get("entrada")], ["trilha", ID, "ruas"])
	assert_eq(go.get("requer"), "ato2_iniciado", "só no Ato II")
	var back: Dictionary = _by_id(m).get("subida_ruas", {})
	assert_eq([back.get("tipo"), back.get("destino"), back.get("entrada")], ["trilha", "ruas", ID])
	assert_true(m.entries.has("ruas") and ruas.entries.has(ID), "entradas dos dois lados")
	assert_true(ruas.door_at(ruas.entry_point(ID)).is_empty())
	var nav := _nav(ruas)
	var start := ruas.entry_point("posto")
	assert_true(_stand(nav, _center(go["celula"]), start) != Vector2.INF, "saída alcançável das ruas")
	assert_true(_reaches(nav, start, ruas.entry_point(ID)), "chegada do centro nas ruas em chão livre")
	assert_true(_stand(_nav(m), _center(back["celula"]), m.entry_point("ruas")) != Vector2.INF, "volta alcançável")


## ~15 comuns válidos (vagando e parados), em chão livre e alcançáveis; atrás de cada parado
## (oposto ao "dir") dá para chegar contornando os outros (golpe de surpresa da faca).
func test_centro_foes() -> void:
	var m := _map()
	var foes: Array = _raw().get("inimigos", [])
	assert_true(foes.size() >= 13 and foes.size() <= 17, "uns 15 comuns: %d" % foes.size())
	var nav := _nav(m)
	var start := m.entry_point("ruas")
	var ids := {}
	var states := {}
	for f: Dictionary in foes:
		var id := String(f["id"])
		assert_eq(f.get("tipo"), "comum")
		assert_false(ids.has(id), "id único " + id)
		ids[id] = true
		assert_true(CampaignEnemies.REST_STATES.has(String(f.get("estado", ""))), "estado " + id)
		states[String(f["estado"])] = true
		var k := WorldMap.DIR_NAMES.find(String(f.get("dir", "")))
		assert_true(k >= 0, "dir " + id)
		var p := _center(f["celula"])
		assert_false(nav._blocked(p), "em chão livre: " + id)
		assert_true(_reaches(nav, start, p), "alcançável: " + id)
		if String(f["estado"]) == "parado":
			var behind := p - Vector2.from_angle(TAU * k / 8.0).normalized() * BEHIND_CELLS * 16.0
			assert_true(_reaches(_nav(m, _avoid(id)), start, behind), "chega por trás de " + id)
	assert_eq(states.size(), 2, "vagando e parados")


## Alcance andando da chegada: todas as interações e portas; e, evitando a área em volta de cada
## infectado, ainda chega nas portas, na delegacia, nos documentos da rua e na volta.
func test_centro_reach_and_bypass() -> void:
	var m := _map()
	var nav := _nav(m)
	var start := m.entry_point("ruas")
	for d in m.interactions:
		assert_true(_stand(nav, _center(d["celula"]), start) != Vector2.INF, "chega em %s" % d["id"])
	for d: Dictionary in m.doors:
		assert_true(_stand(nav, _center(_cell_of(d)), start) != Vector2.INF, "chega na porta " + String(d["id"]))
	var safe := _nav(m, _avoid())
	var by := _by_id(m)
	var targets: Array = STREET_DOCS + ["porta_delegacia", "relogio", "subida_ruas"]
	for s: String in SHOPS:
		targets.append("porta_" + s)
	for id: String in targets:
		assert_true(_stand(safe, _center(_cell_of(by[id])), start) != Vector2.INF, "contorna os infectados até " + id)
