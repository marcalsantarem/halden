extends Node2D
## Chuva leve sobre a tela; continua no modo turno (o mundo não para).

@export var drops := 70

var _p: PackedVector2Array = []
var _rng := RandomNumberGenerator.new()
var _size := Vector2(600, 280)  # até a 1ª pintura (zoom 0.8 em 468×216)


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m
	z_index = 60
	_rng.randomize()
	for i in drops:
		_p.append(Vector2(_rng.randf() * _size.x, _rng.randf() * _size.y))


func _process(delta: float) -> void:
	for i in _p.size():
		var v := _p[i] + Vector2(-40, 260) * delta
		if v.y > _size.y:
			v = Vector2(_rng.randf() * (_size.x + 40.0), -4.0)
		if v.x < -8.0:
			v.x += _size.x + 8.0
		_p[i] = v
	queue_redraw()


func _draw() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var cam := vp.get_camera_2d()
	# Área visível no mundo: a tela dividida pelo zoom (zoom 0.8 mostra mais mundo).
	_size = get_viewport_rect().size / (cam.zoom if cam else Vector2.ONE)
	var origin := (cam.get_screen_center_position() if cam else _size * 0.5) - _size * 0.5
	var col := Color(0.62, 0.68, 0.82, 0.22)
	for v in _p:
		draw_line(origin + v, origin + v + Vector2(-1, 5), col, 1.0)
