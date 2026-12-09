class_name NoiseRing
extends Node2D
## Onda de som: anel que cresce até max_radius e some. Visível no escuro (sem luz).

static var _unshaded: CanvasItemMaterial

var max_radius := 85.0
var color := Color(1, 1, 1, 0.9)
var _t := 0.0
var _dur := 0.5


func _ready() -> void:
	if _unshaded == null:
		_unshaded = CanvasItemMaterial.new()
		_unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = _unshaded
	z_index = 50
	_dur = clampf(max_radius / 260.0, 0.35, 0.8)


func _process(delta: float) -> void:
	_t += delta
	if _t >= _dur:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := _t / _dur
	var r := lerpf(3.0, max_radius, 1.0 - pow(1.0 - k, 2.0))
	var c := color
	c.a *= 1.0 - k
	draw_arc(Vector2.ZERO, r, 0.0, TAU, clampi(int(r * 0.8), 16, 96), c, 1.0)
