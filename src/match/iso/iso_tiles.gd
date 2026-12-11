class_name IsoTiles
extends Node2D
## Desenho do mundo montado por dados (T-052) com as peças do kit iso (`IsoKit`, `WorldMap`).
## Fica na raiz do mundo com a inversa da base da projeção: filhos desenham em px de TELA
## (imagem sem distorção), em to_screen(canto da peça) - âncora.
## - Chão e decalques (camada "decoracao", T-067): assados em blocos de CHUNK px de tela (uma
##   textura por bloco, FLOOR_Z, abaixo de tudo); sem imagem (sem tela) desenha peça a peça.
## - Paredes e objetos: cada peça é cortada em faixas verticais de STRIP px de tela, cada faixa
##   com z_index pela profundidade do meio da caixa no mundo naquela coluna da tela. Assim parede
##   fina e carro comprido ordenam certo com o ator ao longo deles (um z só por peça erra nas pontas).
## - Faixas vizinhas com o mesmo z viram um sprite só (árvore de 1 célula: 1–3 sprites).
## - Peças elevadas (telhado, passarela, letreiro, fios) ordenam pela borda da frente da caixa:
##   ficam por cima de quem está embaixo/atrás e por baixo de quem está na frente.
## - Telhado (T-067): as peças "roof" de um prédio somem juntas com o foco dentro dele ou atrás
##   (alguma delas na frente do foco e sobre o sprite).
## - Itens "sobre" o balcão vão logo depois dele. Paredes e objetos recebem luz sem sombra (máscara 2).
## - Esmaecer (como IsoWalls): peça alta na frente do foco e sobre o sprite dele fica
##   semitransparente; dentro de um prédio, as fachadas dele (`_ext` e canto) também.
## - T-077: peças "hidden" (parede da frente cortada sem peça `_corte`) não são desenhadas;
##   com map.roof_hides falso (prédios fechados), telhado e fachada não somem por "dentro".
## - T-079: peças com "show_in"/"hide_in" (cômodos do mapa) aparecem/somem conforme o cômodo do
##   foco (divisória cheia × cortada, com transição); com "fase" só aparecem nela (set_phase).

const STRIP := 8
const TALL := 28.0  # altura mínima (px) para esmaecer na frente do foco
const ROOF_ALPHA := 0.0  # telhado some (translúcido, as lajes sobrepostas fazem listras)
const INSIDE_ALPHA := 0.12  # fachada do prédio onde o foco está (vidros pontilhados a 0,3 confundem)
const CHUNK := 512  # lado do bloco do chão assado (px de tela)

var focus: Node2D = null
var map: WorldMap = null
var pieces: Array[Piece] = []
var floor_layer: FloorLayer = null
## T-079: fase atual ("noite"/"dia"; vazio vale noite) para as peças com "fase".
var phase := ""


func setup(p_map: WorldMap, kit: IsoKit, p_focus: Node2D = null) -> void:
	map = p_map
	focus = p_focus
	transform = IsoMath.inverse_basis()
	for c in get_children():
		c.queue_free()
	pieces.clear()
	floor_layer = FloorLayer.new()
	floor_layer.name = "Floor"
	for list in [map.floor_cells, map.decals]:
		for f in list:
			var n := String(f["peca"])
			var tex := kit.texture(n)
			if tex:
				floor_layer.items.append([tex, (IsoMath.to_screen(f["pos"]) - kit.anchor(n)).round()])
	add_child(floor_layer)
	floor_layer.bake()
	for info in map.pieces:
		if info.get("hidden", false):
			continue  # só colisão
		var p := make_piece(info, kit)
		if p:
			pieces.append(p)
			add_child(p)
	apply_gates()


## Peças por cômodo/fase já no estado certo, sem transição (montagem e troca de fase).
func apply_gates() -> void:
	var room := ""
	if is_instance_valid(focus) and map != null:
		room = map.room_at(focus.global_position if focus.is_inside_tree() else focus.position)
	for p in pieces:
		if p.gated():
			p.modulate.a = 1.0 if p.shown(room, phase) else 0.0
			p.visible = p.modulate.a > 0.0


func set_phase(p: String) -> void:
	phase = p
	apply_gates()


## Uma peça: nó com as faixas (Sprite2D com região), z por coluna.
static func make_piece(info: Dictionary, kit: IsoKit) -> Piece:
	var n := String(info["peca"])
	var tex := kit.texture(n)
	if tex == null:
		return null
	var p := Piece.new()
	p.name = "%s_%d_%d" % [n, int(info["pos"].x), int(info["pos"].y)]
	p.box = info["box"]
	p.building = String(info.get("predio", ""))
	p.front = bool(info.get("front", false))
	p.roof = bool(info.get("roof", false))
	p.show_in = info.get("show_in", PackedStringArray())
	p.hide_in = info.get("hide_in", PackedStringArray())
	p.phase = String(info.get("fase", ""))
	p.tall = float(kit.piece(n).get("altura", 0)) >= TALL
	p.depth = IsoMath.depth(p.box.get_center())
	var top_left := (IsoMath.to_screen(info["pos"]) - kit.anchor(n)).round()
	var size := Vector2(tex.get_width(), tex.get_height())
	p.screen_rect = Rect2(top_left, size)
	var on_top: bool = info.get("on_top", false)
	var bias := 1 if on_top else 0
	var raised := float(info.get("elev", 0.0)) > 0.0 and not on_top
	var sort_box: Rect2 = info.get("sort_box", p.box)
	var u := 0
	var last: Sprite2D = null
	while u < int(size.x):
		var w := mini(STRIP, int(size.x) - u)
		var sc := top_left.x + u + w * 0.5
		var d := column_front(sort_box, sc) if raised else column_depth(sort_box, sc)
		var z := IsoMath.z_for(Vector2(d, 0)) + bias
		if last and last.z_index == z:
			last.region_rect.size.x += w
		else:
			var s := Sprite2D.new()
			s.texture = tex
			s.centered = false
			s.region_enabled = true
			s.region_rect = Rect2(u, 0, w, size.y)
			s.position = top_left + Vector2(u, 0)
			s.z_as_relative = false
			s.z_index = z
			s.light_mask = 2  # recebe luz, sem sombra (como IsoWalls)
			p.add_child(s)
			last = s
		u += w
	return p


## Profundidade (x + y do mundo) do meio da caixa na coluna sc da tela (reta x - y = sc).
## Fora da caixa, usa a coluna mais perto dela.
static func column_depth(box: Rect2, sc: float) -> float:
	var c := clampf(sc, box.position.x - box.end.y, box.end.x - box.position.y)
	var xa := maxf(box.position.x, box.position.y + c)
	var xb := minf(box.end.x, box.end.y + c)
	return xa + xb - c


## Profundidade da borda da frente da caixa na coluna sc da tela (peças elevadas).
static func column_front(box: Rect2, sc: float) -> float:
	var c := clampf(sc, box.position.x - box.end.y, box.end.x - box.position.y)
	var xb := minf(box.end.x, box.end.y + c)
	return 2.0 * xb - c - 0.5


func _process(delta: float) -> void:
	if not is_instance_valid(focus) or map == null:
		return
	var foot := focus.global_position
	var d := IsoMath.depth(foot)
	var rect := IsoWalls.focus_rect(foot)
	var inside := map.building_at(foot) if map.roof_hides else ""
	var step := IsoWalls.FADE_PER_S * delta
	var roofs := roofs_over(pieces, d, rect, inside, map.roof_hides)
	var room := map.room_at(foot)
	for p in pieces:
		var want := 1.0
		if p.gated() and not p.shown(room, phase):
			want = 0.0
		elif p.roof and roofs.has(p.building):
			want = ROOF_ALPHA
		elif inside != "" and p.building == inside and p.front:
			want = INSIDE_ALPHA
		elif fades(p, d, rect, inside):
			want = IsoWalls.FADE_ALPHA
		if p.modulate.a != want:
			p.modulate.a = move_toward(p.modulate.a, want, step)
			p.visible = p.modulate.a > 0.0


## A peça fica semitransparente com o foco na profundidade d, sprite em rect, dentro de inside.
static func fades(p: Piece, d: float, rect: Rect2, inside: String) -> bool:
	if inside != "" and p.building == inside and p.front:
		return true
	return p.tall and p.depth > d and p.screen_rect.intersects(rect)


## Prédios cujo telhado some: o do foco (dentro) e os que cobrem o sprite dele (atrás).
static func roofs_over(list: Array, d: float, rect: Rect2, inside: String, enabled := true) -> Dictionary:
	var out := {}
	if not enabled:
		return out
	if inside != "":
		out[inside] = true
	for p: Piece in list:
		if p.roof and not out.has(p.building) and p.depth > d and p.screen_rect.intersects(rect):
			out[p.building] = true
	return out


## Peças semitransparentes agora (testes e depuração).
func faded_count() -> int:
	var n := 0
	for p in pieces:
		if p.modulate.a < 1.0:
			n += 1
	return n


class Piece extends Node2D:
	var box := Rect2()  # caixa no mundo
	var screen_rect := Rect2()  # imagem na tela (sem câmera)
	var show_in := PackedStringArray()  # T-079: só com o foco num destes cômodos
	var hide_in := PackedStringArray()  # T-079: some com o foco num destes cômodos
	var phase := ""  # T-079: só nesta fase
	var depth := 0.0
	var building := ""
	var front := false
	var tall := false
	var roof := false

	func gated() -> bool:
		return not show_in.is_empty() or not hide_in.is_empty() or phase != ""

	## Aparece com o foco no cômodo room e a fase now ("" = noite)?
	func shown(room: String, now: String) -> bool:
		if phase != "" and phase != (now if now != "" else "noite"):
			return false
		if not show_in.is_empty() and not show_in.has(room):
			return false
		return not hide_in.has(room)


class FloorLayer extends Node2D:
	var items: Array = []  # [Texture2D, posição na tela]
	var chunks: Array[Sprite2D] = []  # blocos assados (vazio: desenha peça a peça)

	func _ready() -> void:
		z_index = IsoMath.FLOOR_Z
		z_as_relative = false

	## Assa os itens em texturas de CHUNK px (poucos quads no lugar de milhares de tiles).
	## Sem imagem das texturas (sem tela), fica no desenho peça a peça.
	func bake() -> void:
		if items.is_empty():
			return
		var imgs := {}
		var blocks := {}  # Vector2i -> Image
		for it in items:
			var tex: Texture2D = it[0]
			var img: Image = imgs.get(tex)
			if img == null:
				img = tex.get_image()
				if img == null or img.is_empty():
					return
				if img.is_compressed():
					img.decompress()
				img.convert(Image.FORMAT_RGBA8)
				imgs[tex] = img
			var r := Rect2i(Vector2i(it[1]), img.get_size())
			var c0 := Vector2i(floori(float(r.position.x) / CHUNK), floori(float(r.position.y) / CHUNK))
			var c1 := Vector2i(floori(float(r.end.x - 1) / CHUNK), floori(float(r.end.y - 1) / CHUNK))
			for cy in range(c0.y, c1.y + 1):
				for cx in range(c0.x, c1.x + 1):
					var k := Vector2i(cx, cy)
					var block: Image = blocks.get(k)
					if block == null:
						block = Image.create_empty(CHUNK, CHUNK, false, Image.FORMAT_RGBA8)
						blocks[k] = block
					block.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), r.position - k * CHUNK)
		for k: Vector2i in blocks:
			var s := Sprite2D.new()
			s.texture = ImageTexture.create_from_image(blocks[k])
			s.centered = false
			s.position = Vector2(k * CHUNK)
			add_child(s)
			chunks.append(s)
		queue_redraw()

	func _draw() -> void:
		if not chunks.is_empty():
			return
		for it in items:
			draw_texture(it[0], it[1])
