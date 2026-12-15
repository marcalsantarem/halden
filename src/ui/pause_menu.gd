class_name PauseMenu
extends RefCounted
## Estado da PAUSA no jogo (T-111): CONTINUAR, OPÇÕES e MENU INICIAL (pede confirmação e avisa que
## o jogo volta ao último save). Esc ou o botão MENU abrem; a GameUi pausa a árvore; a PauseView
## desenha e trata a entrada. Só lê e chama a GameUi (resume/go_to_menu).

enum Mode { CLOSED, MAIN, OPTIONS, CONFIRM }

const ITEMS: Array[StringName] = [&"resume", &"options", &"menu"]
const LABELS := {&"resume": "pause.resume", &"options": "pause.options", &"menu": "pause.menu"}
const YES := &"yes"
const NO := &"no"
const BTN_W := 150.0
const BTN_H := 26.0
const BTN_GAP := 8.0
const ASK_W := 236.0
const ASK_H := 100.0

var mode := Mode.CLOSED
var selected := 0
var confirm_yes := false
var options := OptionsMenu.new()
var ui: Object  # GameUi (resume, go_to_menu)


func is_open() -> bool:
	return mode != Mode.CLOSED


func open() -> void:
	mode = Mode.MAIN
	selected = 0
	confirm_yes = false


func close() -> void:
	mode = Mode.CLOSED


func move(step: int) -> void:
	selected = posmod(selected + step, ITEMS.size())
	UiSettings.play_ui(&"ui_mover")


func choose(item: StringName) -> void:
	selected = maxi(0, ITEMS.find(item))
	match item:
		&"resume":
			UiSettings.play_ui(&"ui_voltar")
			if ui:
				ui.resume()
			else:
				close()
		&"options":
			UiSettings.play_ui(&"ui_confirmar")
			options.open()
			mode = Mode.OPTIONS
		&"menu":
			UiSettings.play_ui(&"ui_confirmar")
			confirm_yes = false
			mode = Mode.CONFIRM


## Resposta da confirmação: SIM volta ao menu inicial; NÃO volta à pausa.
func answer(yes: bool) -> void:
	if mode != Mode.CONFIRM:
		return
	if yes:
		UiSettings.play_ui(&"ui_confirmar")
		close()
		if ui:
			ui.go_to_menu()
	else:
		UiSettings.play_ui(&"ui_voltar")
		mode = Mode.MAIN


## Volta um nível (Esc): opções/confirmação -> pausa; pausa -> jogo.
func back() -> void:
	match mode:
		Mode.OPTIONS:
			options.back()
			mode = Mode.MAIN
		Mode.CONFIRM:
			answer(false)
		Mode.MAIN:
			choose(&"resume")


# --- Medidas ---

static func button_rects(size: Vector2, safe := Vector4.ZERO) -> Dictionary:
	var top := safe.y
	var bottom := size.y - safe.w
	var cx := (safe.x + size.x - safe.z) / 2.0
	var total := ITEMS.size() * BTN_H + (ITEMS.size() - 1) * BTN_GAP
	var y0 := roundf((top + bottom - total) / 2.0 + 10.0)
	var out := {}
	for i in ITEMS.size():
		out[ITEMS[i]] = Rect2(roundf(cx - BTN_W / 2.0), y0 + i * (BTN_H + BTN_GAP), BTN_W, BTN_H)
	return out


static func confirm_rects(size: Vector2, safe := Vector4.ZERO) -> Dictionary:
	var left := safe.x + 8.0
	var right := size.x - safe.z - 8.0
	var top := safe.y
	var bottom := size.y - safe.w
	var bw := minf(ASK_W, right - left)
	var bh := minf(ASK_H, bottom - top - 8.0)
	var box := Rect2(roundf((left + right - bw) / 2.0), roundf((top + bottom - bh) / 2.0), roundf(bw), roundf(bh))
	var w := minf(80.0, (box.size.x - 48.0) / 2.0)
	var h := 32.0
	var y := box.end.y - h - 10.0
	var cx := box.get_center().x
	return {&"box": box, YES: Rect2(roundf(cx - 8.0 - w), y, roundf(w), h), NO: Rect2(roundf(cx + 8.0), y, roundf(w), h)}


func item_at(pos: Vector2, size: Vector2, safe := Vector4.ZERO) -> StringName:
	var r := button_rects(size, safe)
	for it in ITEMS:
		if (r[it] as Rect2).grow(2).has_point(pos):
			return it
	return &""


## Toque/clique. Retorna true (a pausa engole o toque).
func press_at(pos: Vector2, size: Vector2, safe := Vector4.ZERO) -> bool:
	match mode:
		Mode.MAIN:
			var it := item_at(pos, size, safe)
			if it != &"":
				choose(it)
		Mode.OPTIONS:
			options.press_at(pos, size, safe)
			if options.closed:
				mode = Mode.MAIN
		Mode.CONFIRM:
			var c := confirm_rects(size, safe)
			if (c[YES] as Rect2).grow(2).has_point(pos):
				answer(true)
			elif (c[NO] as Rect2).grow(2).has_point(pos):
				answer(false)
	return true


func hover(pos: Vector2, size: Vector2, safe := Vector4.ZERO) -> void:
	match mode:
		Mode.MAIN:
			var it := item_at(pos, size, safe)
			if it != &"":
				selected = ITEMS.find(it)
		Mode.OPTIONS:
			options.hover(pos, size, safe)
		Mode.CONFIRM:
			var c := confirm_rects(size, safe)
			if (c[YES] as Rect2).has_point(pos):
				confirm_yes = true
			elif (c[NO] as Rect2).has_point(pos):
				confirm_yes = false


## Teclado/controle. Retorna se tratou.
func key(event: InputEvent) -> bool:
	if not event.is_pressed() or event.is_echo():
		return mode == Mode.OPTIONS and options.key(event)
	if mode == Mode.OPTIONS:
		var ok := options.key(event)
		if options.closed:
			mode = Mode.MAIN
		return ok
	if is_pause_key(event):
		back()
		return true
	if mode == Mode.CONFIRM:
		if OptionsMenu._is(event, [&"ui_left", &"move_left", &"ui_right", &"move_right"]):
			confirm_yes = not confirm_yes
			UiSettings.play_ui(&"ui_mover")
		elif OptionsMenu._is(event, [&"ui_accept", &"confirm", &"interact"]):
			answer(confirm_yes)
		else:
			return false
		return true
	if OptionsMenu._is(event, [&"ui_up", &"move_up"]):
		move(-1)
	elif OptionsMenu._is(event, [&"ui_down", &"move_down"]):
		move(1)
	elif OptionsMenu._is(event, [&"ui_accept", &"confirm", &"interact"]):
		choose(ITEMS[selected])
	else:
		return false
	return true


## Esc ou Start do controle.
static func is_pause_key(event: InputEvent) -> bool:
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START:
		return true
	return event.is_action_pressed(&"ui_cancel")


# --- Desenho ---

func draw(ci: CanvasItem, size: Vector2, safe: Vector4, touch_mode: bool) -> void:
	if mode == Mode.OPTIONS:
		options.draw(ci, size, safe, touch_mode)
		return
	ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.03, 0.78))
	var cx := (safe.x + size.x - safe.z) / 2.0
	var r := button_rects(size, safe)
	PixelFont.draw_centered(ci, cx, (r[ITEMS[0]] as Rect2).position.y - 26.0, UiText.t("pause.title"), OptionsMenu.ACCENT, 2)
	for i in ITEMS.size():
		var b: Rect2 = r[ITEMS[i]]
		var f := i == selected and not touch_mode and mode == Mode.MAIN
		ci.draw_rect(b, Color(0.12, 0.11, 0.1) if f else Color(0.07, 0.07, 0.08))
		ci.draw_rect(b, OptionsMenu.TEXT if f else Color(OptionsMenu.TEXT, 0.55), false, 2.0 if f else 1.0)
		PixelFont.draw_centered(ci, b.get_center().x, b.get_center().y - 5, UiText.t(LABELS[ITEMS[i]]), OptionsMenu.TEXT)
	if not touch_mode:
		PixelFont.draw_centered(ci, cx, size.y - safe.w - 12.0, UiText.t("pause.hint_pc"), OptionsMenu.DIM)
	if mode == Mode.CONFIRM:
		_draw_confirm(ci, size, safe, touch_mode)


func _draw_confirm(ci: CanvasItem, size: Vector2, safe: Vector4, touch_mode: bool) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.03, 0.7))
	var c := confirm_rects(size, safe)
	var box: Rect2 = c[&"box"]
	ci.draw_rect(box, Color(0.07, 0.07, 0.08))
	ci.draw_rect(box, OptionsMenu.ACCENT, false, 1.0)
	var cx := box.get_center().x
	var ask := UiText.t("pause.menu_ask")
	var sc := 2 if PixelFont.measure(ask, 2) <= box.size.x - 12.0 else 1
	PixelFont.draw_centered(ci, cx, box.position.y + 9.0, ask, OptionsMenu.TEXT, sc)
	var y := box.position.y + 13.0 + PixelFont.LINE_H * sc
	for line in [UiText.t("pause.menu_sub1"), UiText.t("pause.menu_sub2")]:
		PixelFont.draw_centered(ci, cx, y, line, OptionsMenu.DIM)
		y += PixelFont.LINE_H
	for o in [YES, NO]:
		var b: Rect2 = c[o]
		var f: bool = (o == YES) == confirm_yes and not touch_mode
		ci.draw_rect(b, Color(0.12, 0.11, 0.1) if f else Color(0.07, 0.07, 0.08))
		ci.draw_rect(b, OptionsMenu.TEXT if f else Color(OptionsMenu.TEXT, 0.55), false, 2.0 if f else 1.0)
		PixelFont.draw_centered(ci, b.get_center().x, b.get_center().y - 9.0, UiText.t("menu.yes" if o == YES else "menu.no"), OptionsMenu.TEXT, 2)
