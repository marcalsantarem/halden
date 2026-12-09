extends Control
## Tela "gire o aparelho" em retrato (GDD 3). O jogo fica pausado enquanto aparece.

var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func _process(delta: float) -> void:
	_t += delta


func _draw() -> void:
	var s := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.02, 0.03))
	var c := s / 2.0 - Vector2(0, 14)
	# Aparelho girando de pé para deitado.
	var k := clampf(fmod(_t, 2.4) / 1.2, 0.0, 1.0)
	var ang := -PI / 2.0 * smoothstep(0.2, 0.9, k)
	var half := Vector2(9, 15)
	var pts := PackedVector2Array()
	for v in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
		pts.append(c + (v * half).rotated(ang))
	draw_polyline(pts, Color(0.92, 0.9, 0.82), 1.0)
	draw_circle(c + Vector2(0, 12).rotated(ang), 1.0, Color(0.92, 0.9, 0.82))
	PixelFont.draw_centered(self, s.x / 2.0, c.y + 24, UiText.t("hud.rotate"), Color(0.92, 0.9, 0.82))
	PixelFont.draw_centered(self, s.x / 2.0, c.y + 34, UiText.t("hud.rotate_sub"), Color(0.6, 0.6, 0.62))
