class_name IsoWalls
extends Node2D
## Paredes da sala iso (T-045) desenhadas por código como blocos: cada retângulo de parede do
## mundo (os mesmos do Walls, que segue dando colisão, navegação e sombra) vira células
## quadradas de até CELL px, cada uma com tampa e as duas faces da frente (direita e esquerda
## da tela), z_index pela profundidade do centro (para quadrados, centro basta para ordenar
## com atores fora deles). Desenho em coordenadas do mundo (a câmera projeta).
## Células na frente do foco (jogador) e sobre o sprite dele ficam semitransparentes.

const CELL := 16.0
const HEIGHT := 28.0  # altura da parede em px de tela
const FADE_ALPHA := 0.3
const FADE_PER_S := 5.0
const FADE_GROW := 6.0  # folga em volta do sprite do foco (px de tela)
const SPRITE_BOX := Rect2(-12, -46, 24, 50)  # sprite 32×48 com pé em (0, 0), em px de tela
const BRICK_ROW := 7.0  # altura de uma fiada de tijolo (px de tela)
const BRICK_LEN := 12.0  # comprimento do tijolo (px do mundo)

@export var color := Color(0.34, 0.34, 0.38)  # face esquerda
@export var top_color := Color(0.46, 0.46, 0.5)  # tampa

var cells: Array[Cell] = []
var focus: Node2D = null  # quem as paredes não podem esconder


## Monta as células a partir dos retângulos de parede (mundo).
func setup(rects: Array, p_focus: Node2D = null) -> void:
	focus = p_focus
	for c in cells:
		c.queue_free()
	cells.clear()
	var right := color.darkened(0.25)
	for r in rects:
		var parts := split(r)
		for p: Rect2 in parts:
			var c := Cell.new()
			c.rect = p
			c.position = p.position
			c.right_edge = is_equal_approx(p.end.x, (r as Rect2).end.x)
			c.front_edge = is_equal_approx(p.end.y, (r as Rect2).end.y)
			c.colors = [top_color, color, right]
			c.z_index = IsoMath.z_for(p.get_center())
			c.light_mask = 2  # recebe luz, sem sombra (GDD 4.2)
			c.screen_rect = screen_rect(p)
			c.depth = IsoMath.depth(p.get_center())
			cells.append(c)
			add_child(c)


## Divide o retângulo em células quase quadradas de até CELL px.
static func split(r: Rect2, cell := CELL) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var nx := maxi(1, ceili(r.size.x / cell - 0.001))
	var ny := maxi(1, ceili(r.size.y / cell - 0.001))
	var s := Vector2(r.size.x / nx, r.size.y / ny)
	for j in ny:
		for i in nx:
			out.append(Rect2(r.position + Vector2(i * s.x, j * s.y), s))
	return out


## Área na tela (sem câmera) do bloco: losango da base mais a altura.
static func screen_rect(r: Rect2, h := HEIGHT) -> Rect2:
	var b := IsoMath.screen_bounds(r)
	return Rect2(b.position - Vector2(0, h), b.size + Vector2(0, h))


## A célula esconde o ator com o pé em foot: está na frente e cobre o sprite.
static func occludes(cell_rect: Rect2, foot: Vector2, h := HEIGHT) -> bool:
	if IsoMath.depth(cell_rect.get_center()) <= IsoMath.depth(foot):
		return false
	return screen_rect(cell_rect, h).intersects(focus_rect(foot))


## Área na tela (sem câmera) do sprite do foco com o pé em foot, com a folga do esmaecer.
static func focus_rect(foot: Vector2) -> Rect2:
	return Rect2(IsoMath.to_screen(foot) + SPRITE_BOX.position, SPRITE_BOX.size).grow(FADE_GROW)


func _process(delta: float) -> void:
	if not is_instance_valid(focus):
		return
	var foot := focus.global_position
	var d := IsoMath.depth(foot)
	var sprite := focus_rect(foot)
	var step := FADE_PER_S * delta
	for c in cells:
		var want := FADE_ALPHA if c.depth > d and c.screen_rect.intersects(sprite) else 1.0
		if c.self_modulate.a != want:
			c.self_modulate.a = move_toward(c.self_modulate.a, want, step)


## Células semitransparentes agora (para testes e depuração).
func faded_count() -> int:
	var n := 0
	for c in cells:
		if c.self_modulate.a < 1.0:
			n += 1
	return n


## Um bloco de parede: tampa e as faces da frente (só nas bordas do retângulo original).
class Cell extends Node2D:
	var rect := Rect2()
	var right_edge := true
	var front_edge := true
	var colors: Array = []  # [tampa, face esquerda, face direita]
	var screen_rect := Rect2()
	var depth := 0.0

	func _draw() -> void:
		var s := rect.size
		var h := IsoWalls.HEIGHT
		var up := IsoMath.to_world(Vector2(0, -h))  # "para cima" na tela, no mundo
		var b := Vector2(s.x, 0)
		var c := s
		var d := Vector2(0, s.y)
		var top: Color = colors[0]
		var left: Color = colors[1]
		var right: Color = colors[2]
		if right_edge:
			draw_colored_polygon(PackedVector2Array([b, c, c + up, b + up]), right)
			_bricks(b, c, up, right.darkened(0.25), rect.position.y)
		if front_edge:
			draw_colored_polygon(PackedVector2Array([d, c, c + up, d + up]), left)
			_bricks(d, c, up, left.darkened(0.25), rect.position.x)
		draw_colored_polygon(PackedVector2Array([up, b + up, c + up, d + up]), top)
		var edge := top.lightened(0.18)
		if right_edge:
			draw_line(b + up, c + up, edge)
		if front_edge:
			draw_line(d + up, c + up, edge)

	## Fiadas e juntas de tijolo numa face de p0 a p1 (base), com juntas alinhadas no mundo.
	func _bricks(p0: Vector2, p1: Vector2, up: Vector2, col: Color, world_start: float) -> void:
		var rows := int(IsoWalls.HEIGHT / IsoWalls.BRICK_ROW)
		var along := p1 - p0
		var length := along.length()
		var dir := along / length
		for k in rows + 1:
			var o := up * minf(1.0, k * IsoWalls.BRICK_ROW / IsoWalls.HEIGHT)
			if k > 0 and k < rows:
				draw_line(p0 + o, p1 + o, col)
			if k == rows:
				break
			var o2 := up * minf(1.0, (k + 1) * IsoWalls.BRICK_ROW / IsoWalls.HEIGHT)
			var shift := IsoWalls.BRICK_LEN * 0.5 * (k % 2)
			var first := fposmod(-(world_start + shift), IsoWalls.BRICK_LEN)
			var x := first
			while x < length:
				if x > 0.5:
					draw_line(p0 + dir * x + o, p0 + dir * x + o2, col)
				x += IsoWalls.BRICK_LEN
