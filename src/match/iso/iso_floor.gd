extends Node2D
## Chão da sala iso (T-045): as mesmas áreas e cores do chão 2D, em ladrilhos de `tile` px do
## mundo que a projeção vira losangos; xadrez leve, variação por ladrilho e rejunte de 1 px
## (pixel art por código). Desenho estático no mundo (a câmera projeta).

@export var areas: Array[Rect2] = []:
	set(v):
		areas = v
		queue_redraw()
@export var colors: Array[Color] = []:
	set(v):
		colors = v
		queue_redraw()
@export var tile := 16.0


func _ready() -> void:
	z_index = IsoMath.FLOOR_Z
	z_as_relative = false


## Cor do ladrilho (i, j) da área de cor base c: xadrez e um leve ruído fixo.
static func tile_color(c: Color, i: int, j: int) -> Color:
	var out := c.darkened(0.1) if (i + j) % 2 == 0 else c
	var n := absi((i * 73856093) ^ (j * 19349663)) % 7
	return out.lightened(0.015 * n) if n > 3 else out.darkened(0.012 * n)


func _draw() -> void:
	for k in areas.size():
		var r := areas[k]
		var c: Color = colors[k] if k < colors.size() else Color(0.3, 0.3, 0.3)
		var grout := c.darkened(0.3)
		var y := r.position.y
		while y < r.end.y:
			var x := r.position.x
			while x < r.end.x:
				var i := int(floorf(x / tile))
				var j := int(floorf(y / tile))
				draw_rect(Rect2(x, y, minf(tile, r.end.x - x), minf(tile, r.end.y - y)), tile_color(c, i, j))
				x += tile
			y += tile
		# Rejunte: linhas nas bordas dos ladrilhos (viram as arestas dos losangos).
		var gx := ceilf(r.position.x / tile) * tile
		while gx < r.end.x:
			draw_line(Vector2(gx, r.position.y), Vector2(gx, r.end.y), grout)
			gx += tile
		var gy := ceilf(r.position.y / tile) * tile
		while gy < r.end.y:
			draw_line(Vector2(r.position.x, gy), Vector2(r.end.x, gy), grout)
			gy += tile
