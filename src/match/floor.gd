@tool
extends Node2D
## Chão por áreas coloridas com xadrez leve (para a luz ter onde aparecer).

@export var areas: Array[Rect2] = []:
	set(v):
		areas = v
		queue_redraw()
@export var colors: Array[Color] = []:
	set(v):
		colors = v
		queue_redraw()
@export var tile := 16.0


func _draw() -> void:
	for i in areas.size():
		var r := areas[i]
		var c: Color = colors[i] if i < colors.size() else Color(0.3, 0.3, 0.3)
		draw_rect(r, c)
		var alt := c.darkened(0.12)
		var y := r.position.y
		while y < r.end.y:
			var x := r.position.x
			while x < r.end.x:
				if int(floorf(x / tile) + floorf(y / tile)) % 2 == 0:
					draw_rect(Rect2(x, y, minf(tile, r.end.x - x), minf(tile, r.end.y - y)), alt)
				x += tile
			y += tile
