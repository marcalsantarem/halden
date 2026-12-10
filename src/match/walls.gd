@tool
class_name Walls
extends Node2D
## Paredes e obstáculos por retângulos (mundo): corpo de colisão (camada "walls") e oclusor
## de luz; a navegação parte deles. Não desenha: o desenho é do IsoWalls. Edite no inspetor.

@export var rects: Array[Rect2] = []:
	set(v):
		rects = v
		_rebuild()


func _ready() -> void:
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
