extends Control
## PAUSA (T-111): desenha o PauseMenu da GameUi e trata a entrada enquanto ele está aberto.
## Fica depois de Reading na cena: recebe a entrada antes dos outros e a engole toda.

var ui: GameUi


func _ready() -> void:
	ui = get_parent() as GameUi
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _size() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(384, 216)


func _input(event: InputEvent) -> void:
	if ui == null or not ui.pause.is_open():
		return
	if ui.rotate_overlay and ui.rotate_overlay.visible:
		return
	ui.note_input(event)
	var p := ui.pause
	if event is InputEventScreenTouch:
		if event.pressed:
			p.press_at(event.position, _size(), ui.safe)
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
			p.press_at(event.position, _size(), ui.safe)
	elif event is InputEventMouseMotion:
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			p.hover(event.position, _size(), ui.safe)
		return
	elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction:
		p.key(event)
	elif not (event is InputEventScreenDrag):
		return
	get_viewport().set_input_as_handled()


func _draw() -> void:
	if ui == null or not ui.pause.is_open():
		return
	ui.pause.draw(self, _size(), ui.safe, ui.touch_mode)
