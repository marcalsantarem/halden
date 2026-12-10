class_name MainMenu
extends Control
## Menu inicial (T-047, T-055): título ASHFORD e dois botões grandes, SALA DE TESTE (combate e
## sistemas) e CAMPANHA (o mundo do M3). Toque, clique, teclado (setas/WASD + Enter/Espaço) e
## controle (direcional + A). Sem a cena da campanha no projeto, o botão mostra EM BREVE e não
## faz nada.

const SCENE_TEST_ROOM := "res://src/core/sala_teste.tscn"
const SCENE_CAMPAIGN := "res://src/core/campanha.tscn"
const OPTIONS: Array[StringName] = [&"test_room", &"campaign"]
const LABELS := {&"test_room": "menu.test_room", &"campaign": "menu.campaign"}
const BG := Color(0.03, 0.03, 0.04)
const TEXT := Color(0.92, 0.9, 0.82)
const DIM := Color(0.55, 0.55, 0.57)
const TITLE_COLOR := Color(0.78, 0.16, 0.14)
const BTN_MAX := Vector2(150, 52)
const BTN_GAP := 16.0
const SIDE_PAD := 12.0
const SOON_FLASH_S := 1.2

var campaign_scene := SCENE_CAMPAIGN  # trocável nos testes
var selected := 0
var pending_scene := ""  # cena pedida (troca adiada)
var safe := Vector4.ZERO
var touch_mode := false
var soon_t := 0.0
var _last_win := Vector2.ZERO

@onready var rotate_overlay: Control = get_node_or_null(^"Rotate")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_mode = DisplayServer.is_touchscreen_available()
	UiText.load_locale()
	get_tree().paused = false
	_on_resize()


func _process(delta: float) -> void:
	soon_t = maxf(0.0, soon_t - delta)
	if Vector2(get_tree().root.size) != _last_win:
		_on_resize()
	queue_redraw()


func campaign_available() -> bool:
	return ResourceLoader.exists(campaign_scene)


func scene_for(option: StringName) -> String:
	if option == &"test_room":
		return SCENE_TEST_ROOM
	if option == &"campaign" and campaign_available():
		return campaign_scene
	return ""


## Escolhe a opção: troca de cena (adiada). Campanha ausente: pisca EM BREVE e fica.
func choose(option: StringName) -> bool:
	if pending_scene != "":
		return false
	var path := scene_for(option)
	if path == "":
		soon_t = SOON_FLASH_S
		return false
	pending_scene = path
	if is_inside_tree():
		get_tree().change_scene_to_file.call_deferred(path)
	return true


func move_selection(step: int) -> void:
	selected = posmod(selected + step, OPTIONS.size())


## Retângulos dos botões (px da tela), lado a lado e centralizados dentro da área segura.
static func button_rects(size: Vector2, p_safe := Vector4.ZERO) -> Dictionary:
	var left := p_safe.x + SIDE_PAD
	var right := size.x - p_safe.z - SIDE_PAD
	var top := p_safe.y
	var bottom := size.y - p_safe.w
	var w := minf(BTN_MAX.x, (right - left - BTN_GAP) / 2.0)
	var h := minf(BTN_MAX.y, (bottom - top) * 0.3)
	var cx := (left + right) / 2.0
	var y := roundf(top + (bottom - top) * 0.52 - h / 2.0)
	return {
		&"test_room": Rect2(roundf(cx - BTN_GAP / 2.0 - w), y, roundf(w), roundf(h)),
		&"campaign": Rect2(roundf(cx + BTN_GAP / 2.0), y, roundf(w), roundf(h)),
	}


func option_at(pos: Vector2) -> StringName:
	var rects := button_rects(_size(), safe)
	for o in rects:
		if (rects[o] as Rect2).grow(2).has_point(pos):
			return o
	return &""


## Toque/clique no ponto: escolhe o botão tocado. Retorna se acertou um botão.
func press_at(pos: Vector2) -> bool:
	var o := option_at(pos)
	if o == &"":
		return false
	selected = OPTIONS.find(o)
	choose(o)
	return true


func _unhandled_input(event: InputEvent) -> void:
	if rotate_overlay and rotate_overlay.visible:
		return
	var handled := true
	if event is InputEventScreenTouch:
		touch_mode = true
		handled = event.pressed and press_at(event.position)
	elif event is InputEventMouseButton:
		handled = event.pressed and event.button_index == MOUSE_BUTTON_LEFT and press_at(event.position)
	elif event is InputEventMouseMotion:
		var o := option_at(event.position)
		if o != &"":
			selected = OPTIONS.find(o)
		handled = false
	elif event.is_echo():
		handled = false
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"move_left") \
			or event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"move_up"):
		touch_mode = false
		move_selection(-1)
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"move_right") \
			or event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"move_down"):
		touch_mode = false
		move_selection(1)
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"confirm") \
			or event.is_action_pressed(&"interact"):
		touch_mode = false
		choose(OPTIONS[selected])
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _on_resize() -> void:
	var win := Vector2(get_tree().root.size)
	_last_win = win
	var vp := _size()
	var sr := Rect2(DisplayServer.get_display_safe_area())
	var inside := sr.position.x >= 0 and sr.position.y >= 0 and sr.end.x <= win.x + 1 and sr.end.y <= win.y + 1
	safe = CombatUiLogic.safe_margins(win, sr, vp) if inside else Vector4.ZERO
	if rotate_overlay:
		rotate_overlay.visible = CombatUiLogic.needs_rotation(win)


func _size() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(384, 216)


func _draw() -> void:
	var s := _size()
	draw_rect(Rect2(Vector2.ZERO, s), BG)
	var cx := (safe.x + s.x - safe.z) / 2.0
	var rects := button_rects(s, safe)
	var title_y := maxf(safe.y + 8.0, (rects[OPTIONS[0]] as Rect2).position.y - 58.0)
	PixelFont.draw_centered(self, cx, title_y, UiText.t("menu.title"), TITLE_COLOR, 4)
	for i in OPTIONS.size():
		_draw_button(OPTIONS[i], rects[OPTIONS[i]], i == selected and not touch_mode)
	var hint := UiText.t("menu.hint_touch") if touch_mode else UiText.t("menu.hint_pc")
	PixelFont.draw_centered(self, cx, s.y - safe.w - 14.0, hint, DIM)


func _draw_button(option: StringName, r: Rect2, focused: bool) -> void:
	var on := scene_for(option) != ""
	draw_rect(r, Color(0.12, 0.11, 0.1) if focused else Color(0.07, 0.07, 0.08))
	var edge := TEXT if focused else Color(TEXT, 0.55)
	draw_rect(r, edge if on else Color(DIM, 0.6), false, 2.0 if focused else 1.0)
	var label := UiText.t(LABELS[option])
	var color := TEXT if on else DIM
	var cx := r.get_center().x
	var sc := 2 if PixelFont.measure(label, 2) <= r.size.x - 8.0 else 1  # tela estreita: menor
	if on:
		PixelFont.draw_centered(self, cx, r.get_center().y - 4.5 * sc, label, color, sc)
		return
	PixelFont.draw_centered(self, cx, r.get_center().y - 13.0, label, color, sc)
	var soon_color := TEXT if soon_t > 0.0 and int(soon_t * 6.0) % 2 == 0 else DIM
	PixelFont.draw_centered(self, cx, r.get_center().y + 4.0, UiText.t("menu.soon"), soon_color)
