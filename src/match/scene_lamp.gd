class_name SceneLamp
extends PointLight2D
## Luz de cenário (lâmpada, emergência). Com flicker, pisca de forma irregular.
## O mundo pergunta lights(pos) para saber se um ponto está iluminado.

@export var radius := 90.0
@export var flicker := false
@export var base_energy := 0.9
## Quadradinho da lâmpada no chão (o poste da campanha já tem a luminária desenhada).
@export var fixture := true

var _rng := RandomNumberGenerator.new()
var _t := 0.0
var room: Node = null


func _ready() -> void:
	add_to_group(&"scene_lights")
	texture = LightTextures.radial()
	texture_scale = radius * 2.0 / 128.0
	energy = base_energy
	shadow_enabled = LightConfig.shadows(LightConfig.get_default())
	range_item_cull_mask = 3  # 2: paredes, iluminadas sem sombra
	_rng.randomize()
	if fixture:
		var f := _Fixture.new()
		f.lamp = self
		add_child(f)


func _process(delta: float) -> void:
	if not flicker:
		return
	_t -= delta
	if _t > 0.0:
		return
	# Quase sempre acesa; às vezes apaga por instantes ou fraqueja.
	var r := _rng.randf()
	if energy < base_energy * 0.5:
		energy = base_energy
		_t = _rng.randf_range(0.3, 2.2)
	elif r < 0.35:
		energy = 0.0
		_t = _rng.randf_range(0.04, 0.25)
	elif r < 0.55:
		energy = base_energy * 0.35
		_t = _rng.randf_range(0.05, 0.15)
	else:
		_t = _rng.randf_range(0.1, 0.6)


func is_on() -> bool:
	return enabled and energy >= base_energy * 0.5


## O ponto está sob esta luz (perto do centro e sem parede no meio).
func lights(point: Vector2) -> bool:
	if not is_on() or global_position.distance_to(point) > radius * 0.8:
		return false
	return room == null or room.has_los(global_position, point)


class _Fixture extends Node2D:
	var lamp: SceneLamp

	func _ready() -> void:
		var m := CanvasItemMaterial.new()
		m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = m
		z_index = 2

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var c := lamp.color if lamp.is_on() else Color(0.25, 0.25, 0.25)
		draw_rect(Rect2(-2, -2, 4, 4), c)
