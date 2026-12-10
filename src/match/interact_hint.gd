extends Node2D
## Dica "E USAR" (T-058, PC) sobre o alvo atual do USAR, em px de tela (numa CanvasLayer: fora
## da escuridão do CanvasModulate). No toque some: quem avisa é o botão USAR aceso.

const LIFT_PX := 30.0  # acima do pé do objeto, na tela
const COLOR := Color(1.0, 0.92, 0.7, 0.9)

var room: Node = null


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if room == null or not room.has_method(&"hint_target"):
		return
	var t: Node2D = room.hint_target()
	if t == null:
		return
	var sp := room.get_viewport().get_canvas_transform() * t.global_position
	PixelFont.draw_centered(self, sp.x, sp.y - LIFT_PX, UiText.t("hint.use_pc"), COLOR)
