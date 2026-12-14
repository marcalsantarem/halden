extends Control
## Leitura (T-059): caixa de diálogo embaixo com retrato à esquerda (texto letra a letra) e tela
## de documento (papel no centro, título, local, texto com rolagem, contador DOCUMENTOS n/total).
## Fica depois de Touch na cena: recebe a entrada antes dela e a engole enquanto há leitura.
## Diálogo: clique/toque/E/Espaço completa a fala e depois avança. Documento: clique fora, toque
## (sem arrastar), E ou Esc fecha; roda do mouse, W/S/setas ou arrastar rola.

const PORTRAIT_PATH := "res://assets/ui/retrato_protagonista.png"
const PORTRAIT := 64
const TEXT_SCALE := 1  # mesmo tamanho do texto dos botões (legível no celular como eles)
const LINE_STEP := 10  # PixelFont.LINE_H + 2 (texto normal)
const BOX_H := 46
const BOX_LINES := 3
const PAD := 4
const PAPER_W := 248.0
const TAP_PX := 6.0  # toque que anda menos que isso é toque, não arrasto

const TEXT := Color(0.92, 0.9, 0.82)
const DIM := Color(0.55, 0.55, 0.58)
const BOX_BG := Color(0.04, 0.04, 0.06, 0.88)
const EDGE := Color(0.85, 0.82, 0.72, 0.75)
const SHADE := Color(0, 0, 0, 0.72)
const PAPER := Color(0.8, 0.76, 0.64)
const PAPER_EDGE := Color(0.45, 0.4, 0.3)
const INK := Color(0.13, 0.12, 0.1)
const INK_DIM := Color(0.36, 0.33, 0.27)

var ui: GameUi
var portrait: Texture2D
var _t := 0.0
var _touch := {index = -1, start = Vector2.ZERO, last_y = 0.0, acc = 0.0, dragged = false}


func _ready() -> void:
	ui = get_parent() as GameUi
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists(PORTRAIT_PATH):
		portrait = load(PORTRAIT_PATH) as Texture2D


func _process(delta: float) -> void:
	_t += delta


# --- Medidas (estáticas, para os testes) ---

## T-111: OPÇÕES > TAMANHO DO TEXTO. Normal = TEXT_SCALE; grande = dobro.
static func text_k() -> int:
	return TEXT_SCALE * UiSettings.text_scale()


static func line_step() -> int:
	return PixelFont.LINE_H * text_k() + 2

## Caixa de diálogo -> {box, portrait, text}: caixa embaixo; o retrato 64×64 sobe acima dela.
static func dialogue_layout(size_v: Vector2, safe := Vector4.ZERO) -> Dictionary:
	var left := safe.x + PAD
	var right := size_v.x - safe.z - PAD
	var box_h := BOX_H + BOX_LINES * (line_step() - LINE_STEP)
	var box := Rect2(left, size_v.y - safe.w - PAD - box_h, right - left, box_h)
	var pr := Rect2(box.position.x + PAD, box.end.y - PAD - PORTRAIT, PORTRAIT, PORTRAIT)
	var tx := pr.end.x + 6
	var text := Rect2(tx, box.position.y + 5, box.end.x - 6 - tx, BOX_LINES * line_step())
	return {box = box, portrait = pr, text = text}


## Tela de documento -> {paper, title_y, local_y, rule_y, body}.
static func document_layout(size_v: Vector2, safe := Vector4.ZERO) -> Dictionary:
	var w := minf(PAPER_W, size_v.x - safe.x - safe.z - 2 * PAD)
	var top := safe.y + 14
	var paper := Rect2(roundf((size_v.x - w) / 2.0), top, w, size_v.y - safe.w - 14 - top)
	var body_top := paper.position.y + 34
	var body := Rect2(paper.position.x + 10, body_top, paper.size.x - 20, paper.end.y - 6 - body_top)
	return {paper = paper, title_y = paper.position.y + 5, local_y = paper.position.y + 22, rule_y = paper.position.y + 31, body = body}


static func chars_for(width: float) -> int:
	return int((width + 1) / (PixelFont.ADVANCE * text_k()))


static func body_lines(body: Rect2) -> int:
	return maxi(1, int(body.size.y / line_step()))


## Linhas do texto do documento quebradas na largura do papel.
static func document_wrapped(size_v: Vector2, text: String, safe := Vector4.ZERO) -> PackedStringArray:
	return ReadingState.wrap(text, chars_for(document_layout(size_v, safe).body.size.x))


static func document_max_scroll(size_v: Vector2, text: String, safe := Vector4.ZERO) -> int:
	return maxi(0, document_wrapped(size_v, text, safe).size() - body_lines(document_layout(size_v, safe).body))


func _size() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(384, 216)


# --- Entrada ---

func _input(event: InputEvent) -> void:
	if ui == null or not ui.reading.is_reading():
		_touch.index = -1
		return
	if ui.rotate_overlay and ui.rotate_overlay.visible:
		return
	ui.note_input(event)
	if ui.reading.mode == ReadingState.Mode.DIALOGUE:
		_dialogue_input(event)
	else:
		_document_input(event)
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch \
			or event is InputEventScreenDrag or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()  # lendo: nada chega ao jogo nem aos controles de toque


func _dialogue_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			ui.advance_dialogue()
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
			ui.advance_dialogue()
	elif event.is_pressed() and not event.is_echo() and (event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept")):
		ui.advance_dialogue()


func _document_input(event: InputEvent) -> void:
	var size_v := _size()
	var max_s := document_max_scroll(size_v, String(ui.reading.doc.get("texto", "")), ui.safe)
	if event is InputEventScreenTouch:
		if event.pressed and _touch.index == -1:
			_touch = {index = event.index, start = event.position, last_y = event.position.y, acc = 0.0, dragged = false}
		elif not event.pressed and event.index == _touch.index:
			_touch.index = -1
			if not _touch.dragged:
				ui.close_document()  # toque (sem arrastar) fecha
	elif event is InputEventScreenDrag:
		if event.index == _touch.index:
			if event.position.distance_to(_touch.start) > TAP_PX:
				_touch.dragged = true
			_touch.acc += _touch.last_y - event.position.y
			_touch.last_y = event.position.y
			while absf(_touch.acc) >= LINE_STEP:
				var step := signi(int(_touch.acc))
				ui.reading.scroll_by(step, max_s)
				_touch.acc -= step * LINE_STEP
	elif event is InputEventMouseButton:
		if not event.pressed or event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				ui.reading.scroll_by(-1, max_s)
			MOUSE_BUTTON_WHEEL_DOWN:
				ui.reading.scroll_by(1, max_s)
			MOUSE_BUTTON_LEFT:
				if not (document_layout(size_v, ui.safe).paper as Rect2).has_point(event.position):
					ui.close_document()  # clique fora do papel fecha
	elif event.is_pressed():
		if (event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_cancel")) and not event.is_echo():
			ui.close_document()
		elif event.is_action_pressed(&"move_up") or event.is_action_pressed(&"ui_up"):
			ui.reading.scroll_by(-1, max_s)
		elif event.is_action_pressed(&"move_down") or event.is_action_pressed(&"ui_down"):
			ui.reading.scroll_by(1, max_s)


# --- Desenho ---

func _draw() -> void:
	if ui == null or not ui.reading.is_reading():
		return
	if ui.reading.mode == ReadingState.Mode.DIALOGUE:
		_draw_dialogue(_size())
	else:
		_draw_document(_size())


func _draw_dialogue(size_v: Vector2) -> void:
	var lay := dialogue_layout(size_v, ui.safe)
	var box: Rect2 = lay.box
	draw_rect(box, BOX_BG)
	draw_rect(box, EDGE, false, 1.0)
	_draw_portrait(lay.portrait)
	var text_r: Rect2 = lay.text
	var wrapped := ReadingState.wrap(ui.reading.current_line(), chars_for(text_r.size.x))
	var shown := ReadingState.reveal(wrapped, int(ui.reading.shown))
	var first := maxi(0, shown.size() - BOX_LINES)  # fala longa: as últimas linhas à mostra
	for i in range(first, shown.size()):
		PixelFont.draw(self, Vector2(text_r.position.x, text_r.position.y + (i - first) * line_step()), shown[i], TEXT, text_k())
	if ui.reading.line_done() and fmod(_t, 0.8) < 0.5:  # pronto para avançar
		var last := ui.reading.index >= ui.reading.lines.size() - 1
		PixelFont.draw(self, Vector2(box.end.x - 8, box.end.y - 10), "." if last else ">", TEXT, 1)
	if not ui.touch_mode:
		var hint := UiText.t("read.dialogue_pc")
		PixelFont.draw(self, Vector2(box.end.x - 12 - PixelFont.measure(hint), box.end.y - 10), hint, Color(DIM, 0.9))


func _draw_portrait(r: Rect2) -> void:
	draw_rect(r.grow(1), EDGE)
	if portrait:
		draw_texture_rect(portrait, r, false)
		return
	# Quadro provisório até o retrato da T-060: silhueta de cabeça e ombros.
	draw_rect(r, Color(0.14, 0.13, 0.15))
	var c := r.get_center()
	draw_circle(c + Vector2(0, -6), 13, Color(0.32, 0.3, 0.3))
	draw_rect(Rect2(r.position.x + 12, c.y + 10, r.size.x - 24, r.end.y - c.y - 10), Color(0.32, 0.3, 0.3))


func _draw_document(size_v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, size_v), SHADE)
	var lay := document_layout(size_v, ui.safe)
	var paper: Rect2 = lay.paper
	var cx := paper.get_center().x
	draw_rect(Rect2(paper.position + Vector2(2, 2), paper.size), Color(0, 0, 0, 0.5))
	draw_rect(paper, PAPER)
	draw_rect(paper, PAPER_EDGE, false, 1.0)
	var doc: Dictionary = ui.reading.doc
	var title := String(doc.get("titulo", ""))
	var k := 2 if PixelFont.measure(title, 2) <= paper.size.x - 12 else 1
	PixelFont.draw_centered(self, cx, lay.title_y, title, INK, k, false)
	PixelFont.draw_centered(self, cx, lay.local_y, String(doc.get("local", "")), INK_DIM, 1, false)
	draw_line(Vector2(paper.position.x + 10, lay.rule_y), Vector2(paper.end.x - 10, lay.rule_y), INK_DIM, 1.0)
	var body: Rect2 = lay.body
	var wrapped := document_wrapped(size_v, String(doc.get("texto", "")), ui.safe)
	var n := body_lines(body)
	var max_s := maxi(0, wrapped.size() - n)
	ui.reading.scroll = clampi(ui.reading.scroll, 0, max_s)
	for i in range(ui.reading.scroll, mini(wrapped.size(), ui.reading.scroll + n)):
		PixelFont.draw(self, Vector2(body.position.x, body.position.y + (i - ui.reading.scroll) * line_step()), wrapped[i], INK, text_k(), false)
	if ui.reading.scroll > 0:
		PixelFont.draw(self, Vector2(paper.end.x - 7, body.position.y - 2), "^", INK_DIM, 1, false)
	if ui.reading.scroll < max_s:
		PixelFont.draw(self, Vector2(paper.end.x - 7, body.end.y - 8), "V", INK_DIM, 1, false)
	if ui.reading.docs_total > 0:
		PixelFont.draw_centered(self, size_v.x / 2.0, ui.safe.y + 3, UiText.t("read.counter", {n = ui.reading.docs_read, total = ui.reading.docs_total}), TEXT)
	var hint := UiText.t("read.close_touch" if ui.touch_mode else "read.close_pc")
	if max_s > 0:
		hint = UiText.t("read.scroll_touch" if ui.touch_mode else "read.scroll_pc") + " · " + hint
	PixelFont.draw_centered(self, size_v.x / 2.0, paper.end.y + 3, hint, Color(TEXT, 0.8))
