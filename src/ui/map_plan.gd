class_name MapPlan
extends RefCounted
## Planta simples de um mapa (T-101) a partir do JSON (data/mundo/<id>.json): 1 px por célula
## (chão por tipo, prédios, paredes), portas, baús e nomes das placas (texto da placa até o " - "
## ou " — "). A tela de mapa desenha a imagem projetada no losango iso (mesma orientação do jogo).

const ROAD := Color(0.2, 0.2, 0.22)
const PAVED := Color(0.42, 0.41, 0.38)
const GRASS := Color(0.17, 0.27, 0.15)
const DIRT := Color(0.32, 0.25, 0.17)
const WOOD := Color(0.38, 0.29, 0.19)
const INSIDE := Color(0.48, 0.42, 0.33)
const BUILDING := Color(0.1, 0.09, 0.1)
const BUILDING_EDGE := Color(0.62, 0.57, 0.47)
const WALL := Color(0.78, 0.74, 0.64)

## Palavras do nome da peça de chão -> cor (a primeira que bater vale).
const FLOOR_KINDS := [
	["asfalto", ROAD], ["faixa", ROAD],
	["calcada", PAVED], ["meiofio", PAVED], ["caminho", PAVED], ["entrada", PAVED], ["adro", PAVED],
	["posto", PAVED], ["concreto", PAVED], ["cascalho", PAVED],
	["grama", GRASS], ["mata", GRASS],
	["terra", DIRT], ["lama", DIRT], ["trilha", DIRT],
	["deck", WOOD], ["madeira", WOOD],
]

var id := ""
var size := Vector2i.ZERO
var image: Image = null
var texture: Texture2D = null
var interior := false
## {"text", "cell": Vector2 (centro)}
var labels: Array = []
## Centros (células) das portas e dos baús.
var doors: Array[Vector2] = []
var chests: Array[Vector2] = []

static var _cache := {}


static func floor_color(piece: String) -> Color:
	for k in FLOOR_KINDS:
		if piece.contains(k[0]):
			return k[1]
	return INSIDE


## Planta do mapa (guardada por id); nula se o mapa não existe.
static func for_map(map_id: String) -> MapPlan:
	if _cache.has(map_id):
		return _cache[map_id]
	var path := WorldMap.path_for(map_id)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	var plan: MapPlan = null
	if parsed is Dictionary:
		plan = MapPlan.new()
		plan.id = map_id
		plan.build(parsed)
	_cache[map_id] = plan
	return plan


func build(d: Dictionary) -> void:
	var t: Array = d.get("tamanho", [1, 1])
	size = Vector2i(maxi(1, int(t[0])), maxi(1, int(t[1])))
	interior = bool(d.get("interior", false))
	image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for a in d.get("chao", []):
		var names: Array = a.get("pecas", [a.get("peca", "")])
		_fill(a.get("area", [0, 0, 0, 0]), floor_color(String(names[0]) if not names.is_empty() else ""))
	for b in d.get("predios", []):
		var r: Array = b.get("area", [0, 0, 0, 0])
		_fill(r, BUILDING)
		_edge(r, BUILDING_EDGE)
	for w in d.get("paredes", []):
		var line := int(w.get("linha", 0))
		for i in range(int(w.get("de", 0)), int(w.get("ate", 0))):
			_put(Vector2i(i, line) if String(w.get("eixo", "x")) == "x" else Vector2i(line, i), WALL)
	for o in d.get("objetos", []):
		var p := String(o.get("peca", ""))
		if p.begins_with("parede_") or p.begins_with("canto_"):
			var c: Array = o.get("celula", [0, 0])
			_put(Vector2i(int(c[0]), int(c[1])), WALL)
	var texts := String(d.get("textos", ""))
	var signs := _signs(texts)
	for it in d.get("interacoes", []):
		var c: Array = it.get("celula", [0, 0])
		var center := Vector2(float(c[0]), float(c[1])) + Vector2(0.5, 0.5)
		match String(it.get("tipo", "")):
			"porta":
				doors.append(center)
			"bau":
				chests.append(center)
			_:
				var name := sign_name(String(it.get("fala", "")), signs)
				if name != "":
					labels.append({text = name, cell = center, first = String(it.get("id", "")).begins_with("placa")})
	for it in d.get("portas", []):
		var c: Array = it.get("celula", [0, 0])
		doors.append(Vector2(float(c[0]), float(c[1])) + Vector2(0.5, 0.5))
	# Placas de rua/lugar ("placa_*") antes das caixas de correio: ganham a vaga se encostarem.
	var firsts := labels.filter(func(l: Dictionary) -> bool: return l.first)
	labels = firsts + labels.filter(func(l: Dictionary) -> bool: return not l.first)
	texture = ImageTexture.create_from_image(image)


## "placas" de data/i18n/<textos>_pt_BR.json.
static func _signs(texts: String) -> Dictionary:
	if texts == "":
		return {}
	var path := UiText.localized_path(Interactions.SIGN_TEXTS_FMT % texts)  # T-113
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	var placas: Variant = parsed.get("placas", {}) if parsed is Dictionary else {}
	return placas if placas is Dictionary else {}


## Nome curto da placa da fala ("placa:ruas.rua_tilias" -> "Rua das Tílias"); várias juntas por
## "+": a última placa. Vazio se a fala não é placa.
static func sign_name(fala: String, signs: Dictionary) -> String:
	var name := ""
	for k in fala.split("+", false):
		if not k.begins_with(Interactions.SIGN_PREFIX):
			continue
		var rest := k.trim_prefix(Interactions.SIGN_PREFIX)
		var dot := rest.find(".")
		var text := String(signs.get(rest.substr(dot + 1), "")) if dot > 0 else ""
		if text != "":
			name = text
	for sep in [" — ", " – ", " - "]:
		var i := name.find(sep)
		if i > 0:
			name = name.left(i)
	return ReadingState.clean(name).strip_edges()


func _fill(r: Array, c: Color) -> void:
	var rect := Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])).intersection(Rect2i(Vector2i.ZERO, size))
	if rect.has_area():
		image.fill_rect(rect, c)


func _edge(r: Array, c: Color) -> void:
	var x0 := int(r[0])
	var y0 := int(r[1])
	var x1 := x0 + int(r[2]) - 1
	var y1 := y0 + int(r[3]) - 1
	for x in range(x0, x1 + 1):
		_put(Vector2i(x, y0), c)
		_put(Vector2i(x, y1), c)
	for y in range(y0, y1 + 1):
		_put(Vector2i(x0, y), c)
		_put(Vector2i(x1, y), c)


func _put(p: Vector2i, c: Color) -> void:
	if p.x >= 0 and p.y >= 0 and p.x < size.x and p.y < size.y:
		image.set_pixelv(p, c)


## Cor da célula (testes).
func color_at(p: Vector2i) -> Color:
	return image.get_pixelv(p)


# --- Projeção iso (losango) ---

## Escala e origem para o losango do mapa caber em area: tela = origem + ((x - y) * s, (x + y) * s / 2).
static func fit(map_size: Vector2i, area: Rect2, max_scale := 8.0) -> Dictionary:
	var span := float(map_size.x + map_size.y)
	var s := minf(area.size.x / span, area.size.y * 2.0 / span)
	s = minf(s, max_scale)
	if s >= 1.0:
		s = floorf(s * 2.0) / 2.0  # meio pixel: as bordas ficam limpas
	var w := span * s
	var h := span * s / 2.0
	var top_left := area.position + (area.size - Vector2(w, h)) / 2.0
	return {scale = s, origin = (top_left + Vector2(map_size.y * s, 0)).round()}


static func project(cell: Vector2, s: float, origin: Vector2) -> Vector2:
	return origin + Vector2((cell.x - cell.y) * s, (cell.x + cell.y) * s / 2.0)


## Transformação que leva a imagem (1 px por célula) para o losango.
static func transform(s: float, origin: Vector2) -> Transform2D:
	return Transform2D(Vector2(s, s / 2.0), Vector2(-s, s / 2.0), origin)
