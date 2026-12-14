class_name OptionsMenu
extends RefCounted
## Tela OPÇÕES (T-111), usada no título e na pausa: volumes Geral, Efeitos, Ambiente e Música
## (Audio.set_volume/volume), tamanho do texto (normal/grande) e idioma. Grava em UiSettings.
## Teclado/controle: cima/baixo escolhem a linha, esquerda/direita mudam, Enter no VOLTAR (ou
## Esc) fecha. Toque/clique: botões - e + (ou < e >) em cada linha e VOLTAR embaixo.

const TEXT_ROW := &"text"
const LANG_ROW := &"lang"
const BACK := &"back"
const ROW_LABELS := {
	&"Master": "opt.vol_master", &"Efeitos": "opt.vol_effects", &"Ambiente": "opt.vol_ambient",
	&"Música": "opt.vol_music", TEXT_ROW: "opt.text", LANG_ROW: "opt.lang",
}
const PANEL_W := 300.0
const ROW_H := 20.0
const ROW_STEP := 23.0
const BTN_W := 26.0
const BAR_SEGS := 10
const BAR_W := 70.0
const BACK_W := 110.0
const BACK_H := 22.0
const PAD := 12.0

const BG := Color(0.03, 0.03, 0.04, 0.94)
const TEXT := Color(0.92, 0.9, 0.82)
const DIM := Color(0.55, 0.55, 0.57)
const ACCENT := Color(0.78, 0.16, 0.14)

var selected := 0
var closed := false


func rows() -> Array[StringName]:
	var out: Array[StringName] = []
	out.append_array(UiSettings.BUSES)
	out.append_array([TEXT_ROW, LANG_ROW, BACK])
	return out


func open() -> void:
	selected = 0
	closed = false


func move(step: int) -> void:
	selected = posmod(selected + step, rows().size())
	UiSettings.play_ui(&"ui_mover")


## Muda o valor da linha (passo -1/+1). Retorna se mudou.
func adjust(row: StringName, step: int) -> bool:
	if UiSettings.BUSES.has(row):
		var v := UiSettings.volume(row)
		var nv := clampf(snappedf(v + step * UiSettings.VOLUME_STEP, UiSettings.VOLUME_STEP), 0.0, 1.0)
		if is_equal_approx(nv, v):
			return false
		UiSettings.set_volume(row, nv)
	elif row == TEXT_ROW:
		UiSettings.set_large_text(not UiSettings.large_text)
	elif row == LANG_ROW:
		var ls := UiSettings.available_locales()
		if ls.size() < 2:
			return false
		var i := ls.find(UiSettings.locale())
		UiSettings.set_locale(ls[posmod(i + step, ls.size())])
	else:
		return false
	UiSettings.play_ui(&"ui_mover")
	return true


func back() -> void:
	closed = true
	UiSettings.play_ui(&"ui_voltar")


func value_text(row: StringName) -> String:
	if UiSettings.BUSES.has(row):
		return "%d%%" % roundi(UiSettings.volume(row) * 100.0)
	if row == TEXT_ROW:
		return UiText.t("opt.text_large" if UiSettings.large_text else "opt.text_normal")
	if row == LANG_ROW:
		return UiSettings.locale_name(UiSettings.locale())
	return ""


## Retângulos (px da tela): panel, title_y, cada linha {row, minus, plus} e o VOLTAR.
static func layout(size: Vector2, safe := Vector4.ZERO, n_rows := 6) -> Dictionary:
	var left := safe.x + 6.0
	var right := size.x - safe.z - 6.0
	var top := safe.y + 4.0
	var bottom := size.y - safe.w - 4.0
	var w := minf(PANEL_W, right - left)
	var px := roundf((left + right - w) / 2.0)
	var panel := Rect2(px, top, w, bottom - top)
	var y0 := top + 20.0
	var out := {&"panel": panel, &"title_y": top + 5.0}
	var rows_out := []
	for i in n_rows:
		var y := y0 + i * ROW_STEP
		var row := Rect2(px + 4, y, w - 8, ROW_H)
		var plus := Rect2(row.end.x - BTN_W, y, BTN_W, ROW_H)
		var minus := Rect2(plus.position.x - 6 - BAR_W - 6 - BTN_W, y, BTN_W, ROW_H)
		rows_out.append({&"row": row, &"minus": minus, &"plus": plus})
	out[&"rows"] = rows_out
	var by := y0 + n_rows * ROW_STEP + 2.0
	out[BACK] = Rect2(roundf(px + (w - BACK_W) / 2.0), by, BACK_W, BACK_H)
	return out


## Toque/clique: muda o valor ou fecha. Retorna sempre true (a tela engole o toque).
func press_at(pos: Vector2, size: Vector2, safe := Vector4.ZERO) -> bool:
	var rs := rows()
	var lay := layout(size, safe, rs.size() - 1)
	if (lay[BACK] as Rect2).grow(2).has_point(pos):
		selected = rs.size() - 1
		back()
		return true
	var list: Array = lay[&"rows"]
	for i in list.size():
		var r: Dictionary = list[i]
		if (r[&"minus"] as Rect2).grow(2).has_point(pos):
			selected = i
			adjust(rs[i], -1)
			return true
		if (r[&"plus"] as Rect2).grow(2).has_point(pos):
			selected = i
			adjust(rs[i], 1)
			return true
		if (r[&"row"] as Rect2).has_point(pos):
			selected = i
			if not UiSettings.BUSES.has(rs[i]):
				adjust(rs[i], 1)  # texto/idioma: tocar na linha troca
			return true
	return true


## Mouse em cima: escolhe a linha.
func hover(pos: Vector2, size: Vector2, safe := Vector4.ZERO) -> void:
	var rs := rows()
	var lay := layout(size, safe, rs.size() - 1)
	if (lay[BACK] as Rect2).has_point(pos):
		selected = rs.size() - 1
		return
	var list: Array = lay[&"rows"]
	for i in list.size():
		if ((list[i] as Dictionary)[&"row"] as Rect2).has_point(pos):
			selected = i


## Tecla/controle. Retorna se tratou.
func key(event: InputEvent) -> bool:
	if not event.is_pressed():
		return false
	var rs := rows()
	var row := rs[clampi(selected, 0, rs.size() - 1)]
	if _is(event, [&"ui_up", &"move_up"]) and not event.is_echo():
		move(-1)
	elif _is(event, [&"ui_down", &"move_down"]) and not event.is_echo():
		move(1)
	elif _is(event, [&"ui_left", &"move_left"]):
		adjust(row, -1)
	elif _is(event, [&"ui_right", &"move_right"]):
		adjust(row, 1)
	elif _is(event, [&"ui_cancel"]) and not event.is_echo():
		back()
	elif _is(event, [&"ui_accept", &"confirm", &"interact"]) and not event.is_echo():
		if row == BACK:
			back()
		else:
			adjust(row, 1)
	else:
		return false
	return true


static func _is(event: InputEvent, actions: Array) -> bool:
	for a in actions:
		if event.is_action_pressed(a, true):
			return true
	return false


# --- Desenho ---

func draw(ci: CanvasItem, size: Vector2, safe: Vector4, touch_mode: bool) -> void:
	var rs := rows()
	var lay := layout(size, safe, rs.size() - 1)
	var panel: Rect2 = lay[&"panel"]
	ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.6))
	ci.draw_rect(panel, BG)
	ci.draw_rect(panel, Color(ACCENT, 0.8), false, 1.0)
	var cx := panel.get_center().x
	PixelFont.draw_centered(ci, cx, lay[&"title_y"], UiText.t("opt.title"), TEXT, 2)
	var list: Array = lay[&"rows"]
	for i in list.size():
		var r: Dictionary = list[i]
		var focus := i == selected and not touch_mode
		var rr: Rect2 = r[&"row"]
		if focus:
			ci.draw_rect(rr, Color(0.12, 0.11, 0.1))
			ci.draw_rect(rr, Color(TEXT, 0.7), false, 1.0)
		PixelFont.draw(ci, Vector2(rr.position.x + 5, rr.get_center().y - 5), UiText.t(ROW_LABELS[rs[i]]), TEXT if focus or touch_mode else Color(TEXT, 0.8))
		var mi: Rect2 = r[&"minus"]
		var pl: Rect2 = r[&"plus"]
		var vol := UiSettings.BUSES.has(rs[i])
		var many := vol or rs[i] == TEXT_ROW or UiSettings.available_locales().size() > 1
		_button(ci, mi, "-" if vol else "<", many)
		_button(ci, pl, "+" if vol else ">", many)
		var mid := Rect2(mi.end.x + 6, rr.position.y, pl.position.x - 6 - mi.end.x - 6, ROW_H)
		if vol:
			_draw_bar(ci, mid, UiSettings.volume(rs[i]))
		else:
			PixelFont.draw_centered(ci, mid.get_center().x, mid.get_center().y - 5, value_text(rs[i]), TEXT)
	var b: Rect2 = lay[BACK]
	var bf := selected == rs.size() - 1 and not touch_mode
	ci.draw_rect(b, Color(0.12, 0.11, 0.1) if bf else Color(0.07, 0.07, 0.08))
	ci.draw_rect(b, TEXT if bf else Color(TEXT, 0.55), false, 2.0 if bf else 1.0)
	PixelFont.draw_centered(ci, b.get_center().x, b.get_center().y - 5, UiText.t("opt.back"), TEXT)
	if not touch_mode:
		PixelFont.draw_centered(ci, cx, panel.end.y - 10, UiText.t("opt.hint_pc"), DIM)


func _draw_bar(ci: CanvasItem, r: Rect2, v: float) -> void:
	var seg := (r.size.x - 24.0) / BAR_SEGS
	var on := roundi(v * BAR_SEGS)
	var y := r.get_center().y - 4
	for k in BAR_SEGS:
		var sr := Rect2(r.position.x + k * seg, y, seg - 2, 8)
		ci.draw_rect(sr, ACCENT if k < on else Color(0.2, 0.19, 0.19))
	PixelFont.draw(ci, Vector2(r.end.x - 20, r.get_center().y - 5), "%d" % roundi(v * 100.0), TEXT)


static func _button(ci: CanvasItem, r: Rect2, label: String, on: bool) -> void:
	ci.draw_rect(r, Color(0.07, 0.07, 0.08))
	ci.draw_rect(r, Color(TEXT, 0.6) if on else Color(DIM, 0.4), false, 1.0)
	PixelFont.draw_centered(ci, r.get_center().x, r.get_center().y - 5, label, TEXT if on else DIM)
