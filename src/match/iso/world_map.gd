class_name WorldMap
extends RefCounted
## Mundo montado por dados (T-052): lê um mapa (`data/mundo/*.json`) e o kit iso e devolve o que
## a cena precisa, tudo em px do mundo: chão por célula, peças (paredes por borda, portas,
## janelas, cantos e objetos) com caixa no mundo, retângulos de colisão, luzes, prédios
## (áreas internas) e o ponto de partida. Só dados (testável fora da árvore).
##
## Formato (células de `celula` px; áreas [x, y, largura, altura] em células):
## - "tamanho": [largura, altura] do mundo.
## - "chao": [{"peca" | "pecas": [variações], "area", "pesos"?, "semente"?}] em ordem (a última
##   por cima). Com "pesos", a variação da célula sai de um sorteio fixo (semente, x, y).
## - "paredes": [{"estilo": "lanchonete_ext", "eixo": "x" | "y", "linha", "de", "ate",
##   "portas": [...], "janelas": [...], "especiais": {"célula": "janela_quebrada"}, "predio"}]. Eixo x: peças `_x` na borda de cima das
##   células (de..ate-1, linha); eixo y: peças `_y` na borda esquerda das células (linha, de..ate-1).
## - "objetos": [{"peca", "celula": [x, y], "predio"?}] (cantos também entram aqui). A célula é o
##   canto (0, 0) da área da peça (peças grandes ocupam várias células a partir dela). Peças da
##   camada "decoracao" (decalques de chão) vão para `decals`, desenhadas junto do chão.
## - "solidos": [[x, y, largura, altura]] em células (fração aceita): colisão extra (pilares).
## - "luzes": [{"tipo", "celula": [x, y]}] (centro da célula; tipos em data/luz.json "cenario").
## - "predios": [{"id", "area"}]: dentro da área, as fachadas (`_ext`/canto) do prédio somem.
## - "jogador": [x, y] em células (fração aceita).
## - "interacoes": [{"id", "celula", "tipo", ...}] (T-058): guardadas como vêm; a CAMPANHA cria
##   um Interactable por item. T-072: "trilha" com "destino": "<mapa>" e "entrada": "<nome>"
##   troca de mapa; "destino": "fim" (ou sem destino) é o fim provisório.
## - "entradas" (T-072): {"nome": [x, y] | {"celula": [x, y], "fala"?}}: onde o jogador chega
##   vindo de outro mapa (e a fala ao chegar). T-077: também lista [{"id", "celula", "dir"?,
##   "fala"?}]; "dir" (e, se, s, sw, w, nw, n, ne) é para onde o jogador fica virado.
## - T-099 pistola: item de "interacoes" {"id", "celula", "tipo": "item", "item": "pistola",
##   "balas"?, "fala", "fala_depois"?} (carro de polícia; munição avulsa: "item": "balas",
##   "balas": n). Contrato em interactions.gd.
## - T-101 baú: item de "interacoes" {"id", "celula", "tipo": "bau"} (ex.: "bau_igreja"). Vira
##   Interactable (USAR/E); não muda o mundo: a interface abre a tela de guardar/retirar. O
##   conteúdo é global (todos os baús compartilham) e vai no save em world["bau"]. A peça do
##   baú no mapa é um objeto comum de "objetos"; a interação fica na célula dele ou na da frente.
##   Contrato em interactions.gd.
## - T-105 salvar (decisão 61): item de "interacoes" {"id", "celula", "tipo": "salvar",
##   "fala"?} (ex.: "salvar_igreja"). Vira Interactable (USAR/E), usável quantas vezes quiser
##   (fora de luta): grava o save completo (CONTINUAR abre ali) e o checkpoint de derrota naquele
##   ponto, e mostra "fala" (se houver) e a confirmação curta. Contrato em interactions.gd.
## - "inimigos" (T-085/T-099, lidos por CampaignEnemies): [{"id", "tipo": "ferido" | "comum" |
##   "corredor", "celula": [x, y], "dir"?, "estado"?: "vagando" | "parado", "raio"?}]; mortos ficam
##   no save do mapa (world.mapas.<id>.inimigos: id -> "morto"). Contrato em campaign_enemies.gd.
## - "textos" (T-072): falas e documentos extras (data/i18n/<textos>_pt_BR.json).
## - "fase" (T-072): "dia"/"noite" fixa a fase do mapa (vazio: a da campanha).
## - Objetos com "bloqueio" (T-071, contrato em interactions.gd): passagens forçáveis; os ids em
##   `opened` (load_file) saem do mapa ou viram "peca_aberta".
##
## T-077 (decisão 44) interiores em mapas próprios — contrato de "porta":
## - Ligação em "interacoes" (ou na lista "portas"): {"id", "celula": [x, y], "tipo": "porta",
##   "destino": "<mapa>" | "voltar", "entrada": "<id de entrada do destino>", "retorno"?}.
##   Não vira Interactable (vai para `doors`): troca de mapa ao ENCOSTAR (pisar na célula, sem
##   botão; a célula é a do vão, do lado de dentro de quem entra). A porta só arma depois de o
##   jogador estar fora de todas as portas (chegar em cima de uma não volta na hora).
## - Pilha de retorno (CAMPANHA, vai no save em world.pilha): passar por uma porta empilha
##   {"mapa" atual, "entrada": "retorno" ou o id da porta, "pos": onde o jogador estava antes de
##   pisar nela}. "destino": "voltar" desempilha e volta para essa entrada (pilha vazia: nada; sem ela no mapa, para
##   "pos": a frente da porta). Destino igual ao topo da pilha também desempilha ("entrada" da
##   porta, se houver, vale sobre a da pilha).
## - Fade curto (PrologueFlow.DOOR_FADE_S) na ida e na chegada; save já no mapa novo (CONTINUAR
##   abre no interior); estado por mapa (interações, passagens, eventos) como na T-072.
## - "interior": true: fundo preto fora do mapa, sem chuva nem neblina, e "sem lanterna" vale no
##   mapa todo (escuro de noite). "luz": {"noite": "<perfil>", "dia": "<perfil>"} troca o
##   perfil de ambiente (data/luz.json "ambiente", ex.: "interior_noite"/"interior_dia").
## - Corte das paredes da frente: segmento de "paredes" (ou objeto) com "corte": true usa a
##   peça "<nome>_corte" do kit (meia-altura, do AG08) se existir; senão a peça fica só na
##   colisão (não é desenhada; só as paredes do fundo aparecem).
## - "telhado_some": false desliga o telhado/fachada que some com o jogador dentro ou atrás
##   (prédios fechados por fora); padrão true.
## T-079 (interiores montados): "comodos": [{"id", "area"}] (células) nomeiam cômodos do interior;
## objeto ou segmento de "paredes" com "so_em": [cômodos] só aparece com o jogador num deles e
## com "fora_de": [cômodos] some com ele num deles (divisória cheia vista da frente, cortada
## quando ele entra no cômodo de trás; a colisão não muda). "fase": "noite" | "dia" desenha a
## peça só naquela fase (janelas com a luz de fora).

const DEFAULT_PATH := "res://data/mundo/prologo.json"
const DIR := "res://data/mundo/"
const DEFAULT_ID := "prologo"
const BORDER := 16.0  # espessura das bordas invisíveis em volta do mundo

var cell := 16.0
var world_rect := Rect2()
## {"peca", "pos": Vector2 (canto da célula no mundo)}
var floor_cells: Array = []
## T-110: célula (Vector2i) -> peça de chão (som dos passos).
var floor_grid: Dictionary = {}
## {"peca", "pos", "box": Rect2 (mundo), "solid", "layer", "predio", "front", "on_top",
##  "sort_box": caixa usada na ordem (a da peça de baixo, para itens "sobre"),
##  "elev": z da base (px), "roof": telhado/peça alta do prédio (some com o jogador dentro/atrás)}
var pieces: Array = []
## Decalques de chão: {"peca", "pos"} em ordem de profundidade.
var decals: Array = []
## Colisão extra (mundo).
var extra_solids: Array[Rect2] = []
## {"tipo", "pos": Vector2 (mundo)}
var lights: Array = []
## id -> Rect2 (mundo)
var buildings: Dictionary = {}
var spawn := Vector2.ZERO
## Itens de "interacoes" como no JSON (Interactable.from_dict).
var interactions: Array = []
## "marcos": nome -> célula (Vector2i), pontos de referência do roteiro (T-062).
var marks: Dictionary = {}
var errors: PackedStringArray = []
## T-072: id (nome do arquivo), entradas (nome -> {"pos": Vector2, "fala"}) e fase fixa.
var id := ""
var entries: Dictionary = {}
var phase := ""
## Textos extras do mapa ("textos": "floresta" -> data/i18n/floresta_pt_BR.json).
var texts := ""
## Bloqueios abertos usados na montagem.
var opened: Array = []
## T-077: portas (ligações): {"id", "cell": Vector2i, "rect": Rect2 (mundo), "destino",
## "entrada", "retorno"}.
var doors: Array = []
var interior := false
## Perfis de ambiente por fase ("noite"/"dia" -> nome em data/luz.json "ambiente").
var light_profiles: Dictionary = {}
var roof_hides := true
## T-079: cômodos (id -> Rect2 no mundo), para "so_em"/"fora_de".
var rooms: Dictionary = {}

const BACK := "voltar"
## Nomes de "dir" das entradas na ordem do dir8 (IsoMath: 0 = e ... 2 = s ... 6 = n).
const DIR_NAMES := ["e", "se", "s", "sw", "w", "nw", "n", "ne"]


## Caminho do mapa pelo id ("floresta" -> res://data/mundo/floresta.json).
static func path_for(map_id: String) -> String:
	return DIR + map_id + ".json"


static func id_from_path(path: String) -> String:
	return path.get_file().get_basename()


## Ponto de chegada da entrada (sem ela: o "jogador" do mapa).
func entry_point(name: String) -> Vector2:
	return entries[name]["pos"] if entries.has(name) else spawn


func entry_line(name: String) -> String:
	return String(entries[name]["fala"]) if entries.has(name) else ""


## Direção (dir8) da entrada; -1 sem "dir".
func entry_dir(name: String) -> int:
	return int(entries[name].get("dir", -1)) if entries.has(name) else -1


## Porta (ligação) cuja célula contém o ponto (mundo); vazio fora de todas.
func door_at(p: Vector2) -> Dictionary:
	for d: Dictionary in doors:
		if (d["rect"] as Rect2).has_point(p):
			return d
	return {}


static func load_file(path := DEFAULT_PATH, kit: IsoKit = null, open_ids: Array = []) -> WorldMap:
	var parsed: Variant = null
	if FileAccess.file_exists(path):
		parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	var m := WorldMap.new()
	m.id = id_from_path(path)
	m.opened = open_ids.duplicate()
	if typeof(parsed) != TYPE_DICTIONARY:
		m.errors.append("mapa inválido: %s" % path)
		return m
	m.build(parsed, kit if kit else IsoKit.load_file())
	return m


func build(data: Dictionary, kit: IsoKit) -> void:
	cell = kit.cell
	var size: Array = data.get("tamanho", [0, 0])
	world_rect = Rect2(0, 0, float(size[0]) * cell, float(size[1]) * cell)
	_build_floor(data.get("chao", []), kit)
	for w in data.get("paredes", []):
		_build_wall(w, kit)
	var objects: Array = data.get("objetos", [])
	if not opened.is_empty():
		objects = Interactions.open_objects(objects, opened)
	for o in objects:
		var c: Array = o.get("celula", [0, 0])
		_add_piece(kit, String(o.get("peca", "")), Vector2i(int(c[0]), int(c[1])), String(o.get("predio", "")), bool(o.get("corte", false)), o)
	decals.sort_custom(func(a: Dictionary, b: Dictionary): return IsoMath.depth(a["pos"]) < IsoMath.depth(b["pos"]))
	for r in data.get("solidos", []):
		extra_solids.append(_cells_rect(r))
	for l in data.get("luzes", []):
		var c: Array = l.get("celula", [0, 0])
		lights.append({"tipo": String(l.get("tipo", "lampada")), "pos": (Vector2(float(c[0]), float(c[1])) + Vector2(0.5, 0.5)) * cell})
	for b in data.get("predios", []):
		buildings[String(b.get("id", ""))] = _cells_rect(b.get("area", [0, 0, 0, 0]))
	for b in data.get("comodos", []):
		rooms[String(b.get("id", ""))] = _cells_rect(b.get("area", [0, 0, 0, 0]))
	var j: Array = data.get("jogador", [0, 0])
	spawn = Vector2(float(j[0]), float(j[1])) * cell
	interactions = []
	for d in data.get("interacoes", []):
		if String(d.get("tipo", "")) == "porta":
			_add_door(d)
		else:
			interactions.append(d.duplicate(true))
	for d in data.get("portas", []):
		_add_door(d)
	var mk: Variant = data.get("marcos", {})
	if mk is Dictionary:
		for k in mk:
			var a: Variant = mk[k]
			if a is Array and a.size() >= 2:
				marks[String(k)] = Vector2i(int(a[0]), int(a[1]))
	var en: Variant = data.get("entradas", {})
	if en is Dictionary:
		for k in en:
			_add_entry(String(k), en[k])
	elif en is Array:
		for e in en:
			if e is Dictionary:
				_add_entry(String(e.get("id", "")), e)
	phase = String(data.get("fase", ""))
	texts = String(data.get("textos", ""))
	interior = bool(data.get("interior", false))
	var lp: Variant = data.get("luz", {})
	if lp is Dictionary:
		light_profiles = lp.duplicate()
	roof_hides = bool(data.get("telhado_some", true))


func _add_entry(name: String, e: Variant) -> void:
	var c: Variant = e.get("celula") if e is Dictionary else e
	if name == "" or not (c is Array and c.size() >= 2):
		return
	var dir := -1
	if e is Dictionary and e.has("dir"):
		dir = DIR_NAMES.find(String(e["dir"]))
		if dir < 0:
			errors.append("entrada %s: dir inválida %s" % [name, e["dir"]])
	entries[name] = {"pos": Vector2(float(c[0]), float(c[1])) * cell,
			"fala": String(e.get("fala", "")) if e is Dictionary else "", "dir": dir}


func _add_door(d: Dictionary) -> void:
	var c: Array = d.get("celula", [0, 0])
	var cl := Vector2i(int(c[0]), int(c[1]))
	var dest := String(d.get("destino", ""))
	if dest == "":
		errors.append("porta sem destino: " + String(d.get("id", "")))
	doors.append({"id": String(d.get("id", "")), "cell": cl, "rect": Rect2(Vector2(cl) * cell, Vector2(cell, cell)),
			"destino": dest, "entrada": String(d.get("entrada", "")), "retorno": String(d.get("retorno", ""))})


func _cells_rect(a: Array) -> Rect2:
	return Rect2(float(a[0]) * cell, float(a[1]) * cell, float(a[2]) * cell, float(a[3]) * cell)


## Chão por célula: cada área pinta suas células (a última vence); "pecas" alterna por ruído fixo.
func _build_floor(areas: Array, kit: IsoKit) -> void:
	var grid := {}
	for a in areas:
		var names: Array = a.get("pecas", [a.get("peca", "")])
		var weights: Array = a.get("pesos", [])
		var seed := int(a.get("semente", 0))
		var r: Array = a.get("area", [0, 0, 0, 0])
		for y in range(int(r[1]), int(r[1]) + int(r[3])):
			for x in range(int(r[0]), int(r[0]) + int(r[2])):
				var k := weighted(x, y, seed, weights) if weights.size() == names.size() else variant(x, y, names.size())
				var n := String(names[k])
				if not kit.has(n):
					errors.append("peça de chão desconhecida: " + n)
					continue
				grid[Vector2i(x, y)] = n
	var keys := grid.keys()
	keys.sort_custom(func(p: Vector2i, q: Vector2i): return p.x + p.y < q.x + q.y or (p.x + p.y == q.x + q.y and p.x < q.x))
	for k: Vector2i in keys:
		floor_cells.append({"peca": grid[k], "pos": Vector2(k) * cell})
	floor_grid = grid


## T-110: peça de chão no ponto do mundo ("" fora do chão pintado).
func floor_at(pos: Vector2) -> String:
	return String(floor_grid.get(Vector2i(floori(pos.x / cell), floori(pos.y / cell)), ""))


## Índice fixo de variação do chão para a célula (x, y) entre n peças.
static func variant(x: int, y: int, n: int) -> int:
	if n <= 1:
		return 0
	var h := absi((x * 73856093) ^ (y * 19349663))
	return 0 if h % 5 < 3 else 1 + (h / 5) % (n - 1)


## Índice sorteado (fixo por célula e semente) com os pesos dados.
static func weighted(x: int, y: int, seed: int, weights: Array) -> int:
	var h := absi(((x * 73856093) ^ (y * 19349663) ^ (seed * 83492791)) * 2654435761 % 1000003)
	var total := 0.0
	for w in weights:
		total += float(w)
	var r := float(h % 10007) / 10007.0 * total
	var acc := 0.0
	for i in weights.size():
		acc += float(weights[i])
		if r < acc:
			return i
	return weights.size() - 1


## Números do JSON (float) como inteiros.
static func ints(a: Array) -> Array[int]:
	var out: Array[int] = []
	for v in a:
		out.append(int(v))
	return out


## Segmento de parede: uma peça por célula da borda (porta, janela ou lisa).
func _build_wall(w: Dictionary, kit: IsoKit) -> void:
	var axis := String(w.get("eixo", "x"))
	var line := int(w.get("linha", 0))
	var door_cells := ints(w.get("portas", []))
	var windows := ints(w.get("janelas", []))
	var special: Dictionary = w.get("especiais", {})
	var cut := bool(w.get("corte", false))
	for i in range(int(w.get("de", 0)), int(w.get("ate", 0))):
		var kind := "porta" if door_cells.has(i) else ("janela" if windows.has(i) else "lisa")
		kind = String(special.get(str(i), kind))
		var name := "parede_%s_%s_%s" % [String(w.get("estilo", "")), kind, axis]
		var c := Vector2i(i, line) if axis == "x" else Vector2i(line, i)
		_add_piece(kit, name, c, String(w.get("predio", "")), cut, w)


## T-077: peça cortada (parede da frente do interior): "<nome>_corte" do kit ou escondida.
## T-079: "so_em"/"fora_de"/"fase" de src (objeto ou segmento) vão para "show_in"/"hide_in"/"fase".
func _add_piece(kit: IsoKit, name: String, c: Vector2i, building: String, cut := false, src: Dictionary = {}) -> void:
	if not kit.has(name):
		errors.append("peça desconhecida: " + name)
		return
	var hidden := false
	if cut:
		if kit.has(name + "_corte"):
			name += "_corte"
		else:
			hidden = true
	var pos := Vector2(c) * cell
	if kit.layer(name) == "decoracao":
		decals.append({"peca": name, "pos": pos})
		return
	var b := kit.box(name)
	var p: Dictionary = kit.piece(name)
	var elev := float(p.get("elevacao", 0))
	var layer := kit.layer(name)
	pieces.append({
		"peca": name, "pos": pos, "box": Rect2(pos + b.position, b.size), "solid": kit.solid(name),
		"layer": kit.layer(name), "predio": building,
		"front": name.contains("_ext") or name.begins_with("canto_"),
		"on_top": p.has("sobre"),
		"sort_box": Rect2(pos + b.position, b.size),
		"elev": elev,
		"roof": building != "" and (layer == "telhado" or (elev > 0.0 and not p.has("sobre"))),
		"hidden": hidden,
		"show_in": _strings(src.get("so_em", [])), "hide_in": _strings(src.get("fora_de", [])),
		"fase": String(src.get("fase", "")),
	})
	if p.has("sobre"):
		_sort_on(pieces[-1], String(p["sobre"]))


## Item "sobre" outra peça (ex.: caixa no balcão) ordena pela caixa dela (e vai logo depois).
func _sort_on(item: Dictionary, base: String) -> void:
	for q in pieces:
		if q != item and q["pos"] == item["pos"] and String(q["peca"]).begins_with(base):
			item["sort_box"] = q["box"]
			return


## Retângulos de colisão (mundo): peças sólidas, juntando vizinhas alinhadas, mais as bordas.
func solid_rects() -> Array[Rect2]:
	var rs: Array[Rect2] = []
	for p in pieces:
		if p["solid"] and (p["box"] as Rect2).has_area():
			rs.append(p["box"])
	rs.append_array(extra_solids)
	rs = merge_rects(rs)
	var w := world_rect
	rs.append(Rect2(w.position.x - BORDER, w.position.y - BORDER, w.size.x + BORDER * 2, BORDER))
	rs.append(Rect2(w.position.x - BORDER, w.end.y, w.size.x + BORDER * 2, BORDER))
	rs.append(Rect2(w.position.x - BORDER, w.position.y, BORDER, w.size.y))
	rs.append(Rect2(w.end.x, w.position.y, BORDER, w.size.y))
	return rs


## Junta retângulos encostados com a mesma faixa (mesmo y e altura, ou mesmo x e largura).
static func merge_rects(input: Array[Rect2]) -> Array[Rect2]:
	var rs := input.duplicate()
	var changed := true
	while changed:
		changed = false
		for i in rs.size():
			for j in range(i + 1, rs.size()):
				var a: Rect2 = rs[i]
				var b: Rect2 = rs[j]
				var same_row := is_equal_approx(a.position.y, b.position.y) and is_equal_approx(a.size.y, b.size.y) \
						and (is_equal_approx(a.end.x, b.position.x) or is_equal_approx(b.end.x, a.position.x))
				var same_col := is_equal_approx(a.position.x, b.position.x) and is_equal_approx(a.size.x, b.size.x) \
						and (is_equal_approx(a.end.y, b.position.y) or is_equal_approx(b.end.y, a.position.y))
				if same_row or same_col:
					rs[i] = a.merge(b)
					rs.remove_at(j)
					changed = true
					break
			if changed:
				break
	return rs


static func _strings(a: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if a is Array:
		for v in a:
			out.append(String(v))
	return out


## Cômodo (T-079) cuja área contém o ponto (mundo); "" fora de todos.
func room_at(p: Vector2) -> String:
	for id in rooms:
		if (rooms[id] as Rect2).has_point(p):
			return id
	return ""


## Prédio cuja área contém o ponto (mundo); "" fora de todos.
func building_at(p: Vector2) -> String:
	for id in buildings:
		if (buildings[id] as Rect2).has_point(p):
			return id
	return ""
