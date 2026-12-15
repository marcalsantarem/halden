extends "res://tests/test_case.gd"
## Interiores dos 5 estabelecimentos do centro (T-135; decisões 72–75; textos da T-131): dados (só de
## dia, textos do centro, paredes da loja), falas e documentos, portas e volta (centro ↔ interior),
## a faca na parede da Lareira (item, peça troca ao pegar), o rádio das Ferragens (id do fim do M9),
## poucos infectados dentro e alcance andando da porta.

const SHOPS := {"lareira": "lareira_dentro", "lanchonete_relogio": "relogio_lanchonete_dentro",
		"padaria": "padaria_dentro", "mercearia": "mercearia_dentro", "ferragens": "ferragens_dentro"}
const DOCS := {"lareira": ["bilhete_cozinha"], "lanchonete_relogio": ["caderno_lanchonete"],
		"padaria": ["diario_padaria"], "mercearia": [], "ferragens": ["caderno_ferragens", "aviso_delegacia"]}
## Infectados dentro: poucos (decisão 72: uns 15 na rua + poucos).
const MAX_FOES := 2


func _map(id: String, open_ids: Array = []) -> WorldMap:
	return WorldMap.load_file(WorldMap.path_for(id), IsoKit.load_file(), open_ids)


func _raw(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(WorldMap.path_for(id)))


func _center(c: Variant) -> Vector2:
	return (Vector2(float(c[0]), float(c[1])) + Vector2(0.5, 0.5)) * 16.0


func _nav(m: WorldMap) -> NavGrid:
	return CampaignWorld.build_fast_nav(m.world_rect, m.solid_rects(), Player.RADIUS + 0.5)


func _reaches(nav: NavGrid, from: Vector2, to: Vector2) -> bool:
	if nav._blocked(to):
		return false
	var path := nav.path(from, to)
	return nav.clear(from, to) or (path.size() > 0 and path[-1].distance_to(to) < 1.0)


## Ponto livre ao lado do objeto (até 22 px), alcançável de from.
func _stand(nav: NavGrid, p: Vector2, from: Vector2) -> Vector2:
	for r in [0.0, 8.0, 10.0, 12.0, 14.0, 16.0, 18.0, 20.0, 22.0]:
		for k in 16:
			var c: Vector2 = p + Vector2.from_angle(TAU * k / 16.0) * r
			if _reaches(nav, from, c):
				return c
	return Vector2.INF


func _inter(m: WorldMap, id: String) -> Dictionary:
	for d in m.interactions:
		if String(d["id"]) == id:
			return d
	return {}


func test_interiores_data_and_texts() -> void:
	var inter := Interactions.load_file()
	CampaignWorld.add_texts(inter, CampaignWorld.TEXTS_FMT % "centro")
	var docs := {}
	var items := 0
	for id: String in SHOPS:
		var m := _map(id)
		assert_true(m.errors.is_empty(), "%s sem erros: %s" % [id, m.errors])
		assert_eq(m.phase, "dia", id + ": só de dia (decisão 72)")
		assert_eq(m.texts, "centro", id)
		assert_true(m.interior, id + ": interior")
		assert_false(m.roof_hides, id)
		assert_true(m.pieces.size() > 40 and m.decals.size() >= 2, id + ": detalhado")
		var walls := 0
		var front := false
		for p in m.pieces:
			var n := String(p["peca"])
			walls += 1 if n.begins_with("parede_%s_int_" % id) else 0
			front = front or n == "parede_%s_int_porta_vidro_y" % id
			assert_false(n.contains("_noite"), "%s: só de dia (%s)" % [id, n])
		assert_true(walls >= 15, "%s: paredes da loja (%d)" % [id, walls])
		assert_true(front, id + ": frente de vidro com a porta")
		assert_eq(m.entry_line("porta"), SHOPS[id], id + ": fala de chegada")
		assert_false(inter.lines(SHOPS[id]).is_empty(), id + ": fala " + SHOPS[id])
		for d in m.interactions:
			for k in ["fala", "fala_depois"]:
				if d.has(k):
					assert_false(inter.lines(String(d[k])).is_empty(), "%s: fala %s" % [id, d[k]])
			if d.has("documento"):
				assert_true(inter.documents.has(String(d["documento"])), "%s: documento %s" % [id, d["documento"]])
				docs[String(d["documento"])] = id
			if String(d["tipo"]) == "item":
				items += 1
		for doc: String in DOCS[id]:
			assert_eq(docs.get(doc), id, "%s em %s" % [doc, id])
	assert_eq(items, 1, "a faca é o único item do centro")
	assert_eq(docs.size(), 5, "5 documentos dentro (T-131)")
	assert_eq(CampaignWorld.documents_total(), 24, "total sem mudar: os documentos já estavam nos textos")


## Portas: a do centro liga no interior (entrada "porta") e a saída volta na entrada do interior no
## centro, fora da porta; a chegada fica longe da porta da rua.
func test_interiores_doors() -> void:
	var centro := _map("centro")
	for id: String in SHOPS:
		var m := _map(id)
		var into := {}
		for d: Dictionary in centro.doors:
			if d["destino"] == id:
				into = d
		assert_eq([into.get("id"), into.get("entrada")], ["porta_" + id, "porta"], "porta do centro para " + id)
		assert_true(m.entries.has("porta"), id + ": entrada porta")
		assert_true(m.door_at(m.entry_point("porta")).is_empty(), id + ": chega fora da porta")
		assert_eq(m.doors.size(), 1, id + ": uma porta (a da rua)")
		var out: Dictionary = m.doors[0]
		assert_eq([out.get("destino"), out.get("entrada")], ["centro", id], id + ": volta para o centro")
		assert_true(centro.entries.has(id) and centro.door_at(centro.entry_point(id)).is_empty(), id + ": volta fora")
		var nav := _nav(m)
		var c: Vector2 = (Vector2(out["cell"]) + Vector2(0.5, 0.5)) * 16.0
		assert_true(_reaches(nav, m.entry_point("porta"), c), id + ": chega andando na porta da rua")


## Lareira: a faca na barra magnética (item "faca", fala faca_achada); ao pegar, a peça vira a barra
## vazia (bloqueio "faca_parede" com peca_aberta).
func test_lareira_faca() -> void:
	var m := _map("lareira")
	var d := _inter(m, "faca")
	assert_eq([d.get("tipo"), d.get("item"), d.get("fala"), d.get("abre")], ["item", "faca", "faca_achada", "faca_parede"])
	var faca := 0
	for o: Dictionary in _raw("lareira")["objetos"]:
		if String(o.get("bloqueio", "")) == "faca_parede":
			faca += 1
			assert_eq([o["peca"], o.get("peca_aberta")], ["faca_parede_x", "faca_parede_vazia_x"])
	assert_eq(faca, 1, "uma faca na parede")
	var names := func(mm: WorldMap) -> Array:
		var out := []
		for p in mm.pieces:
			out.append(String(p["peca"]))
		return out
	assert_true(names.call(m).has("faca_parede_x") and not names.call(m).has("faca_parede_vazia_x"), "faca na parede")
	var taken := _map("lareira", ["faca_parede"])
	assert_true(names.call(taken).has("faca_parede_vazia_x") and not names.call(taken).has("faca_parede_x"),
			"depois de pegar: barra vazia")
	assert_eq(String(_inter(m, "bilhete_cozinha").get("documento", "")), "bilhete_cozinha", "bilhete junto da faca")
	assert_true(_center(d["celula"]).distance_to(_center(_inter(m, "bilhete_cozinha")["celula"])) <= 3 * 16.0)
	assert_eq(m.room_at(_center(d["celula"])), "cozinha", "faca na cozinha")


## Ferragens: o rádio do escritório (id do fim do M9, T-137) e o aviso da delegacia.
func test_ferragens_radio() -> void:
	var m := _map("ferragens")
	var d := _inter(m, "radio_ferragens")
	assert_eq([d.get("tipo"), d.get("fala")], ["fala", "radio_achado+radio_delegacia"])
	assert_eq(m.room_at(_center(d["celula"])), "escritorio", "rádio no escritório")
	assert_eq(m.room_at(_center(_inter(m, "aviso_delegacia")["celula"])), "escritorio", "aviso no escritório")


## Alcance andando da porta: todas as interações; infectados poucos, válidos, em chão livre e alcançáveis.
func test_interiores_reach_and_foes() -> void:
	var total := 0
	for id: String in SHOPS:
		var m := _map(id)
		var nav := _nav(m)
		var start := m.entry_point("porta")
		assert_false(nav._blocked(start), id + ": chegada em chão livre")
		for d in m.interactions:
			assert_true(_stand(nav, _center(d["celula"]), start) != Vector2.INF, "%s: chega em %s" % [id, d["id"]])
		for f: Dictionary in _raw(id).get("inimigos", []):
			total += 1
			assert_eq(f.get("tipo"), "comum", id)
			assert_true(CampaignEnemies.REST_STATES.has(String(f.get("estado", ""))), "%s: estado" % id)
			assert_true(WorldMap.DIR_NAMES.find(String(f.get("dir", ""))) >= 0, "%s: dir" % id)
			var p := _center(f["celula"])
			assert_false(nav._blocked(p), "%s: %s em chão livre" % [id, f["id"]])
			assert_true(_reaches(nav, start, p), "%s: %s alcançável" % [id, f["id"]])
			assert_true(p.distance_to(start) > 4 * 16.0, "%s: %s longe da porta" % [id, f["id"]])
	assert_true(total >= 1 and total <= MAX_FOES, "poucos infectados dentro: %d" % total)
