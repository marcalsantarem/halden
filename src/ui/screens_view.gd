extends Control
## Telas de inventário, baú e mapa (T-101): desenho e entrada. Estado e ações em InventoryUi
## (ui.screens). Fica entre Touch e Reading na cena: recebe a entrada antes dos controles de toque
## e a engole enquanto há tela aberta; o documento aberto do inventário (Reading) vem por cima.
## PC: W/S (setas) escolhe, A/D troca de lado (baú) ou de mapa, E/Enter usa, Esc fecha (na lista
## de documentos, volta); I e M alternam inventário e mapa. Mouse: clique no botão da linha (ou
## na linha, no baú e nos documentos); roda rola. Toque: o mesmo com o dedo; arrastar rola.

const TEXT := Color(0.92, 0.9, 0.82)
const DIM := Color(0.55, 0.55, 0.58)
const GOOD := Color(0.5, 0.92, 0.5)
const BAD := Color(1.0, 0.6, 0.45)
const SHADE := Color(0, 0, 0, 0.72)
const BOX_BG := Color(0.04, 0.04, 0.06, 0.94)
const EDGE := Color(0.85, 0.82, 0.72, 0.75)
const ROW_BG := Color(0.1, 0.1, 0.12, 0.9)
const ROW_SEL := Color(0.25, 0.22, 0.18, 0.95)
const BTN_BG := Color(0.05, 0.05, 0.07, 0.8)
const TAP_PX := 6.0
const ME := Color(1.0, 0.35, 0.3)
const DOOR := Color(1.0, 0.85, 0.4)
const CHEST := Color(0.55, 0.85, 1.0)

var ui: GameUi
var _t := 0.0
var _touch := {index = -1, start = Vector2.ZERO, last_y = 0.0, acc = 0.0, dragged = false}


func _ready() -> void:
	ui = get_parent() as GameUi
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	_t += delta


func _size() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(384, 216)


func _inv() -> InventoryUi:
	return ui.screens


func _cols() -> int:
	return 2 if _inv().screen == InventoryUi.Screen.CHEST else 1


func _visible() -> int:
	return InventoryUi.visible_rows(_size(), ui.safe, _cols())


# --- Entrada ---

func _input(event: InputEvent) -> void:
	if ui == null or not _inv().is_open():
		_touch.index = -1
		return
	if ui.reading.is_reading() or (ui.rotate_overlay and ui.rotate_overlay.visible):
		return  # documento aberto por cima: a ReadingView trata
	ui.note_input(event)
	handle(event)
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch \
			or event is InputEventScreenDrag or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()  # tela aberta: nada chega ao jogo nem aos controles


## Trata um evento (público para os testes).
func handle(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch.index == -1:
			_touch = {index = event.index, start = event.position, last_y = event.position.y, acc = 0.0, dragged = false}
		elif not event.pressed and event.index == _touch.index:
			_touch.index = -1
			if not _touch.dragged:
				tap(event.position)
	elif event is InputEventScreenDrag:
		if event.index == _touch.index:
			if event.position.distance_to(_touch.start) > TAP_PX:
				_touch.dragged = true
			_touch.acc += _touch.last_y - event.position.y
			_touch.last_y = event.position.y
			while absf(_touch.acc) >= InventoryUi.ROW_H:
				var step := signi(int(_touch.acc))
				_inv().scroll_by(step, _visible())
				_touch.acc -= step * InventoryUi.ROW_H
	elif event is InputEventMouseButton:
		if not event.pressed or event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_inv().scroll_by(-1, _visible())
			MOUSE_BUTTON_WHEEL_DOWN:
				_inv().scroll_by(1, _visible())
			MOUSE_BUTTON_LEFT:
				tap(event.position)
	elif event is InputEventKey or event is InputEventJoypadButton:
		_key(event)


func _key(event: InputEvent) -> void:
	if not event.is_pressed():
		return
	var inv := _inv()
	var echo := event.is_echo()
	if event.is_action_pressed(&"move_up", true) or event.is_action_pressed(&"ui_up", true):
		inv.move_sel(-1, _visible())
	elif event.is_action_pressed(&"move_down", true) or event.is_action_pressed(&"ui_down", true):
		inv.move_sel(1, _visible())
	elif echo:
		return
	elif event.is_action_pressed(&"move_left") or event.is_action_pressed(&"ui_left"):
		_side(-1)
	elif event.is_action_pressed(&"move_right") or event.is_action_pressed(&"ui_right"):
		_side(1)
	elif event.is_action_pressed(&"ui_cancel"):
		inv.back()
	elif _is_key(event, GameUi.INVENTORY_KEY):
		if inv.screen == InventoryUi.Screen.MAP:
			ui.switch_screen(InventoryUi.Screen.INVENTORY)
		else:
			ui.close_screen()
	elif _is_key(event, GameUi.MAP_KEY):
		if inv.screen == InventoryUi.Screen.INVENTORY:
			ui.switch_screen(InventoryUi.Screen.MAP)
		else:
			ui.close_screen()
	elif event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"confirm"):
		_accept()


static func _is_key(event: InputEvent, key: Key) -> bool:
	return event is InputEventKey and event.physical_keycode == key


func _side(step: int) -> void:
	var inv := _inv()
	if inv.screen == InventoryUi.Screen.CHEST:
		inv.set_col(inv.col + step)
	elif inv.screen == InventoryUi.Screen.MAP:
		inv.cycle_map(step)


func _accept() -> void:
	var inv := _inv()
	if inv.screen == InventoryUi.Screen.INVENTORY:
		inv.activate(inv.sel)
	elif inv.screen == InventoryUi.Screen.CHEST:
		inv.chest_move(inv.col, inv.sel)
		inv.keep_visible(_visible())


## Toque/clique na tela (px). Retorna se acertou algo.
func tap(pos: Vector2) -> bool:
	var size_v := _size()
	var inv := _inv()
	if InventoryUi.close_rect(size_v, ui.safe).grow(2).has_point(pos):
		inv.back()
		return true
	match inv.screen:
		InventoryUi.Screen.MAP:
			if inv.maps.size() > 1:
				var arrows := InventoryUi.arrow_rects(size_v, ui.safe)
				for step in arrows:
					if (arrows[step] as Rect2).grow(2).has_point(pos):
						inv.cycle_map(step)
						return true
		InventoryUi.Screen.INVENTORY:
			var list := InventoryUi.list_rect(size_v, ui.safe)
			var rs := inv.rows()
			for k in range(_visible()):
				var i: int = inv.scroll + k
				if i >= rs.size():
					break
				var row := InventoryUi.row_rect(list, k)
				if not row.has_point(pos):
					continue
				if inv.docs_open or InventoryUi.action_rect(row).grow(2).has_point(pos):
					inv.activate(i)
				else:
					inv.sel = i
				return true
		InventoryUi.Screen.CHEST:
			for c in 2:
				var list := InventoryUi.list_rect(size_v, ui.safe, c, 2)
				var rs := inv.chest_rows(c)
				for k in range(_visible()):
					var i: int = (inv.scroll if c == inv.col else 0) + k
					if i >= rs.size():
						break
					if InventoryUi.row_rect(list, k).has_point(pos):
						inv.chest_move(c, i)
						return true
	return false


# --- Desenho ---

func _draw() -> void:
	if ui == null or not _inv().is_open():
		return
	var size_v := _size()
	var inv := _inv()
	draw_rect(Rect2(Vector2.ZERO, size_v), SHADE)
	var panel := InventoryUi.panel_rect(size_v, ui.safe)
	draw_rect(panel, BOX_BG)
	draw_rect(panel, EDGE, false, 1.0)
	var close_label := UiText.t("inv.back" if inv.docs_open else "inv.close")
	_draw_button(InventoryUi.close_rect(size_v, ui.safe), close_label, TEXT)
	match inv.screen:
		InventoryUi.Screen.INVENTORY:
			_draw_inventory(size_v, panel)
		InventoryUi.Screen.CHEST:
			_draw_chest(size_v, panel)
		InventoryUi.Screen.MAP:
			_draw_map(size_v, panel)
	var foot_y := panel.end.y - InventoryUi.FOOT_H + 4
	if inv.note_t > 0.0:
		PixelFont.draw_centered(self, panel.get_center().x, foot_y, inv.note, Color(GOOD, minf(1.0, inv.note_t / 0.3)))
	else:
		PixelFont.draw_centered(self, panel.get_center().x, foot_y, _hint(), Color(TEXT, 0.7))


func _hint() -> String:
	var inv := _inv()
	var touch := ui.touch_mode
	match inv.screen:
		InventoryUi.Screen.INVENTORY:
			if inv.docs_open:
				return UiText.t("inv.docs_hint_touch" if touch else "inv.docs_hint_pc")
			return UiText.t("inv.hint_touch" if touch else "inv.hint_pc")
		InventoryUi.Screen.CHEST:
			return UiText.t("chest.hint_touch" if touch else "chest.hint_pc")
		InventoryUi.Screen.MAP:
			if inv.maps.size() > 1:
				return UiText.t("map.hint_touch" if touch else "map.hint_pc")
			return "" if touch else UiText.t("map.hint_pc_one")
	return ""


func _title(panel: Rect2, text: String) -> void:
	PixelFont.draw(self, Vector2(panel.position.x + 6, panel.position.y + 8), text, TEXT)


func _draw_button(r: Rect2, label: String, col: Color, edge := EDGE) -> void:
	draw_rect(r, BTN_BG)
	draw_rect(r, edge, false, 1.0)
	PixelFont.draw_centered(self, r.get_center().x, r.get_center().y - 5, label, col)


func _draw_inventory(size_v: Vector2, panel: Rect2) -> void:
	var inv := _inv()
	if inv.docs_open:
		_title(panel, UiText.t("inv.docs_title", {n = inv.docs_read().size(), total = inv.docs_total()}))
	else:
		_title(panel, UiText.t("inv.title") + "  ·  " + UiText.t("inv.paused"))
	var list := InventoryUi.list_rect(size_v, ui.safe)
	var rs := inv.rows()
	var n := _visible()
	for k in range(n):
		var i: int = inv.scroll + k
		if i >= rs.size():
			break
		var r: Dictionary = rs[i]
		var row := InventoryUi.row_rect(list, k)
		var selected := i == inv.sel
		draw_rect(row, ROW_SEL if selected else ROW_BG)
		if selected and not ui.touch_mode:
			draw_rect(row, EDGE, false, 1.0)
		var ty := row.position.y + (row.size.y - PixelFont.LINE_H) / 2.0
		PixelFont.draw(self, Vector2(row.position.x + 4, ty), r.label, TEXT)
		var act := InventoryUi.action_rect(row)
		if r.count != "":
			var cw := PixelFont.measure(r.count)
			PixelFont.draw(self, Vector2(act.position.x - 6 - cw, ty), r.count, Color(TEXT, 0.8))
		if r.action == &"":
			continue
		if r.ok:
			_draw_button(act, UiText.t("inv.act.%s" % r.action), TEXT, GOOD if selected else EDGE)
		elif r.why != "":
			PixelFont.draw_centered(self, act.get_center().x, ty, r.why, GOOD if r.why == UiText.t("inv.in_hand") else Color(BAD, 0.8))
	_draw_scroll_marks(list, inv.scroll, rs.size(), n)


func _draw_scroll_marks(list: Rect2, scroll: int, total: int, n: int) -> void:
	if scroll > 0:
		PixelFont.draw(self, Vector2(list.end.x - 4, list.position.y - 8), "^", DIM)
	if scroll + n < total:
		PixelFont.draw(self, Vector2(list.end.x - 4, list.end.y - 6), "V", DIM)


func _draw_chest(size_v: Vector2, panel: Rect2) -> void:
	var inv := _inv()
	_title(panel, UiText.t("chest.title") + "  ·  " + UiText.t("inv.paused"))
	var n := _visible()
	for c in 2:
		var list := InventoryUi.list_rect(size_v, ui.safe, c, 2)
		var head := UiText.t("chest.bag" if c == 0 else "chest.box")
		PixelFont.draw_centered(self, list.get_center().x, list.position.y - 10, head, TEXT if c == inv.col else DIM)
		var rs := inv.chest_rows(c)
		var sc: int = inv.scroll if c == inv.col else 0
		if rs.is_empty():
			PixelFont.draw_centered(self, list.get_center().x, list.position.y + 5, UiText.t("chest.empty"), DIM)
		for k in range(n):
			var i := sc + k
			if i >= rs.size():
				break
			var row := InventoryUi.row_rect(list, k)
			var selected := c == inv.col and i == inv.sel
			draw_rect(row, ROW_SEL if selected else ROW_BG)
			if selected and not ui.touch_mode:
				draw_rect(row, EDGE, false, 1.0)
			var ty := row.position.y + (row.size.y - PixelFont.LINE_H) / 2.0
			var arrow := ">" if c == 0 else "<"
			if c == 0:
				PixelFont.draw(self, Vector2(row.position.x + 4, ty), rs[i].label, TEXT)
				PixelFont.draw(self, Vector2(row.end.x - 8, ty), arrow, Color(TEXT, 0.6))
			else:
				PixelFont.draw(self, Vector2(row.position.x + 4, ty), arrow, Color(TEXT, 0.6))
				PixelFont.draw(self, Vector2(row.position.x + 12, ty), rs[i].label, TEXT)
			var cnt: String = rs[i].count
			if cnt != "":
				var cx := row.end.x - 12 - PixelFont.measure(cnt) if c == 0 else row.end.x - 4 - PixelFont.measure(cnt)
				PixelFont.draw(self, Vector2(cx, ty), cnt, Color(TEXT, 0.8))
		_draw_scroll_marks(list, sc, rs.size(), n)


func _draw_map(size_v: Vector2, panel: Rect2) -> void:
	var inv := _inv()
	var id := inv.shown_map()
	var name := InventoryUi.map_name(id)
	var multi := inv.maps.size() > 1
	if multi:
		var arrows := InventoryUi.arrow_rects(size_v, ui.safe)
		_draw_button(arrows[-1], "<", TEXT)
		_draw_button(arrows[1], ">", TEXT)
		var mid: float = ((arrows[-1] as Rect2).end.x + (arrows[1] as Rect2).position.x) / 2.0
		PixelFont.draw_centered(self, mid, panel.position.y + 8, "%s  %d/%d" % [name, inv.map_index + 1, inv.maps.size()], TEXT)
	else:
		_title(panel, name)
	var area := InventoryUi.map_rect(size_v, ui.safe)
	var plan := MapPlan.for_map(id)
	if plan == null:
		PixelFont.draw_centered(self, area.get_center().x, area.get_center().y - 4, UiText.t("map.none"), DIM)
		return
	var f := MapPlan.fit(plan.size, area.grow(-4))
	var s: float = f.scale
	var o: Vector2 = f.origin
	draw_set_transform_matrix(MapPlan.transform(s, o))
	draw_texture(plan.texture, Vector2.ZERO)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var dot := maxf(2.0, roundf(s))
	for d in plan.doors:
		var p := MapPlan.project(d, s, o)
		draw_rect(Rect2(p - Vector2(dot, dot) / 2.0, Vector2(dot, dot)), DOOR)
	for c in plan.chests:
		var p := MapPlan.project(c, s, o)
		draw_rect(Rect2(p - Vector2(dot, dot) / 2.0, Vector2(dot, dot)), CHEST)
	var used: Array[Rect2] = []
	for l in plan.labels:
		var p := MapPlan.project(l.cell, s, o)
		var w := PixelFont.measure(l.text)
		var r := Rect2(p.x - w / 2.0 - 1, p.y - 9, w + 2, PixelFont.LINE_H)
		if not area.encloses(r) or used.any(func(u: Rect2) -> bool: return u.intersects(r)):
			continue
		used.append(r)
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color(TEXT, 0.8))
		PixelFont.draw_centered(self, p.x, p.y - 9, l.text, Color(TEXT, 0.9))
	var me: Variant = inv.player_cell()
	if me != null:
		var p := MapPlan.project(me, s, o)
		var blink := fmod(_t, 0.8) < 0.55
		draw_circle(p, 3.0, Color(0, 0, 0, 0.7))
		draw_circle(p, 2.0, ME if blink else Color(ME, 0.5))
	_draw_legend(area, me != null, not plan.doors.is_empty(), not plan.chests.is_empty())


func _draw_legend(area: Rect2, me: bool, doors: bool, chests: bool) -> void:
	var items: Array = []
	if me:
		items.append([ME, UiText.t("map.you")])
	if doors:
		items.append([DOOR, UiText.t("map.door")])
	if chests:
		items.append([CHEST, UiText.t("map.chest")])
	var x := area.position.x + 2
	var y := area.end.y - 8
	for it in items:
		draw_rect(Rect2(x, y + 3, 3, 3), it[0])
		PixelFont.draw(self, Vector2(x + 5, y), it[1], Color(TEXT, 0.8))
		x += 5 + PixelFont.measure(it[1]) + 8
