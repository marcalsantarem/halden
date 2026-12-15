class_name Credits
## Tela CRÉDITOS (T-111): lista simples (chaves credits.01, credits.02... em ordem; linha com #
## no começo é título). Qualquer toque, clique, Enter ou Esc volta.

const TEXT := Color(0.92, 0.9, 0.82)
const DIM := Color(0.55, 0.55, 0.57)
const ACCENT := Color(0.78, 0.16, 0.14)
const LINE_STEP := 10.0


## Linhas -> [{text, head}].
static func lines() -> Array:
	var out := []
	var keys := UiText.all_keys()
	var i := 1
	while keys.has("credits.%02d" % i):
		var l := UiText.t("credits.%02d" % i)
		i += 1
		var head := l.begins_with("#")
		out.append({text = l.trim_prefix("#"), head = head})
	return out


static func height() -> float:
	return lines().size() * LINE_STEP


static func draw(ci: CanvasItem, size: Vector2, safe: Vector4, touch_mode: bool, t: float) -> void:
	var ls := lines()
	var cx := (safe.x + size.x - safe.z) / 2.0
	var top := safe.y + 6.0
	var bottom := size.y - safe.w - 14.0
	var y := maxf(top + 20.0, roundf((top + bottom - height()) / 2.0) + 8.0)
	ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.82))
	PixelFont.draw_centered(ci, cx, top, UiText.t("credits.title"), ACCENT, 2)
	for l in ls:
		PixelFont.draw_centered(ci, cx, y, l.text, ACCENT.lightened(0.25) if l.head else TEXT)
		y += LINE_STEP
	var hint := UiText.t("credits.hint_touch" if touch_mode else "credits.hint_pc")
	PixelFont.draw_centered(ci, cx, size.y - safe.w - 11.0, hint, Color(DIM, 0.6 + 0.4 * absf(sin(t * 2.0))))
