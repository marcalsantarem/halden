class_name IsoTiles
extends Node2D
## Desenho do mundo montado por dados (T-052) com as peças do kit iso (`IsoKit`, `WorldMap`).
## Fica na raiz do mundo com a inversa da base da projeção: filhos desenham em px de TELA
## (imagem sem distorção), em to_screen(canto da peça) - âncora.
## - Chão: um nó só (FLOOR_Z, abaixo de tudo) que desenha todas as células.
## - Paredes e objetos: cada peça é cortada em faixas verticais de STRIP px de tela, cada faixa
##   com z_index pela profundidade do meio da caixa no mundo naquela coluna da tela. Assim parede
##   fina e carro comprido ordenam certo com o ator ao longo deles (um z só por peça erra nas pontas).
## - Itens "sobre" o balcão vão logo depois dele. Paredes e objetos recebem luz sem sombra (máscara 2).
## - Esmaecer (como IsoWalls): peça alta na frente do foco e sobre o sprite dele fica
##   semitransparente; dentro de um prédio, as fachadas dele (`_ext` e canto) também.

const STRIP := 8
const TALL := 28.0  # altura mínima (px) para esmaecer na frente do foco

var focus: Node2D = null
var map: WorldMap = null
var pieces: Array[Piece] = []
var floor_layer: FloorLayer = null


func setup(p_map: WorldMap, kit: IsoKit, p_focus: Node2D = null) -> void:
	map = p_map
	focus = p_focus
	transform = IsoMath.inverse_basis()
	for c in get_children():
		c.queue_free()
	pieces.clear()
	floor_layer = FloorLayer.new()
	floor_layer.name = "Floor"
	for f in map.floor_cells:
		var n := String(f["peca"])
		var tex := kit.texture(n)
		if tex:
			floor_layer.items.append([tex, (IsoMath.to_screen(f["pos"]) - kit.anchor(n)).round()])
	add_child(floor_layer)
	for info in map.pieces:
		var p := make_piece(info, kit)
		if p:
			pieces.append(p)
			add_child(p)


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
	p.tall = float(kit.piece(n).get("altura", 0)) >= TALL
	p.depth = IsoMath.depth(p.box.get_center())
	var top_left := (IsoMath.to_screen(info["pos"]) - kit.anchor(n)).round()
	var size := Vector2(tex.get_width(), tex.get_height())
	p.screen_rect = Rect2(top_left, size)
	var bias := 1 if info.get("on_top", false) else 0
	var sort_box: Rect2 = info.get("sort_box", p.box)
	var u := 0
	while u < int(size.x):
		var w := mini(STRIP, int(size.x) - u)
		var s := Sprite2D.new()
		s.texture = tex
		s.centered = false
		s.region_enabled = true
		s.region_rect = Rect2(u, 0, w, size.y)
		s.position = top_left + Vector2(u, 0)
		s.z_as_relative = false
		s.z_index = IsoMath.z_for(Vector2(column_depth(sort_box, top_left.x + u + w * 0.5), 0)) + bias
		s.light_mask = 2  # recebe luz, sem sombra (como IsoWalls)
		p.add_child(s)
		u += w
	return p


## Profundidade (x + y do mundo) do meio da caixa na coluna sc da tela (reta x - y = sc).
## Fora da caixa, usa a coluna mais perto dela.
static func column_depth(box: Rect2, sc: float) -> float:
	var c := clampf(sc, box.position.x - box.end.y, box.end.x - box.position.y)
	var xa := maxf(box.position.x, box.position.y + c)
	var xb := minf(box.end.x, box.end.y + c)
	return xa + xb - c


func _process(delta: float) -> void:
	if not is_instance_valid(focus) or map == null:
		return
	var foot := focus.global_position
	var d := IsoMath.depth(foot)
	var rect := IsoWalls.focus_rect(foot)
	var inside := map.building_at(foot)
	var step := IsoWalls.FADE_PER_S * delta
	for p in pieces:
		var want := IsoWalls.FADE_ALPHA if fades(p, d, rect, inside) else 1.0
		if p.modulate.a != want:
			p.modulate.a = move_toward(p.modulate.a, want, step)


## A peça fica semitransparente com o foco na profundidade d, sprite em rect, dentro de inside.
static func fades(p: Piece, d: float, rect: Rect2, inside: String) -> bool:
	if inside != "" and p.building == inside and p.front:
		return true
	return p.tall and p.depth > d and p.screen_rect.intersects(rect)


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
	var depth := 0.0
	var building := ""
	var front := false
	var tall := false


class FloorLayer extends Node2D:
	var items: Array = []  # [Texture2D, posição na tela]

	func _ready() -> void:
		z_index = IsoMath.FLOOR_Z
		z_as_relative = false

	func _draw() -> void:
		for it in items:
			draw_texture(it[0], it[1])
