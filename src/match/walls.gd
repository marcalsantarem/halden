@tool
class_name Walls
extends Node2D
## Paredes e obstáculos por retângulos: corpo de colisão (camada "walls"),
## forma colorida e oclusor de luz. Edite os retângulos no inspetor.

@export var rects: Array[Rect2] = []:
	set(v):
		rects = v
		_rebuild()
@export var color := Color(0.34, 0.34, 0.38):
	set(v):
		color = v
		_rebuild()
@export var top_color := Color(0.46, 0.46, 0.5)  # aresta de cima (3/4)


func _ready() -> void:
	light_mask = 2  # a face da parede recebe luz, mas não sombra (GDD 4.2)
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for c in get_children():
		c.queue_free()
	for r in rects:
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = r.size
		shape.shape = rect
		shape.position = r.get_center()
		body.add_child(shape)
		var poly := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		var occ := LightOccluder2D.new()
		var op := OccluderPolygon2D.new()
		op.polygon = poly
		occ.occluder = op
		body.add_child(occ)
		add_child(body)
	queue_redraw()


func _draw() -> void:
	for r in rects:
		draw_rect(r, color)
		draw_rect(Rect2(r.position, Vector2(r.size.x, minf(3.0, r.size.y))), top_color)
