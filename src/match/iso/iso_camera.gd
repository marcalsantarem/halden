class_name IsoCamera
extends Node
## Câmera da sala iso (T-045): segue o alvo projetado e põe a projeção iso na transformação do
## canvas (o Camera2D não faz inclinação). Assim o mundo segue em coordenadas do mundo e o mouse
## (get_global_mouse_position) e a GameUi (world_to_screen/screen_to_world pela transformação
## do canvas) já convertem certo. Zoom de data/camera.json; offset em px de tela (enquadramento
## do encontro, T-040); limites = retângulo na tela do mundo projetado.
## T-073: tremor (shake): deslocamento aleatório em px de tela que diminui até parar.

var target: Node2D = null
var zoom := CameraConfig.zoom()
var offset := Vector2.ZERO
var bounds := Rect2()  # em px de tela (sem câmera); vazio = sem limites
var _tween: Tween
## Tremor (T-073): tempo restante, duração, força (px de tela sem zoom) e deslocamento atual.
var shake_left := 0.0
var shake_time := 0.0
var shake_strength := 0.0
var shake_offset := Vector2.ZERO


func _ready() -> void:
	process_priority = -100  # antes da interface: marcas e mira usam a câmera deste quadro


func _process(delta: float) -> void:
	update_shake(delta)
	apply()


## Treme a câmera por duration s (força em px de tela sem zoom, caindo até 0).
func shake(duration: float, strength := 3.0) -> void:
	shake_time = maxf(duration, 0.01)
	shake_left = shake_time
	shake_strength = strength


func is_shaking() -> bool:
	return shake_left > 0.0


func update_shake(delta: float) -> void:
	if shake_left <= 0.0:
		shake_offset = Vector2.ZERO
		return
	shake_left = maxf(0.0, shake_left - delta)
	var k := shake_left / shake_time
	shake_offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake_strength * k


func view_size() -> Vector2:
	return get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(384, 216)


## Meia área visível em px de tela sem zoom.
func half_view() -> Vector2:
	return view_size() / zoom / 2.0


## Centro da tela (px de tela sem câmera): alvo projetado preso nos limites, mais o offset.
func center() -> Vector2:
	var c := IsoMath.to_screen(target.global_position if target and target.is_inside_tree() else (target.position if target else Vector2.ZERO))
	if bounds.has_area():
		c = CameraConfig.clamp_center(c, bounds, half_view())
	return c + offset + shake_offset


## Transformação do canvas: projeção iso, depois câmera (centro no meio da tela, zoom).
static func canvas_xform(p_center: Vector2, p_zoom: float, p_view: Vector2) -> Transform2D:
	var origin := (p_view * 0.5 - p_center * p_zoom).round()
	return Transform2D(Vector2(p_zoom, 0), Vector2(0, p_zoom), origin) * IsoMath.transform()


func apply() -> void:
	if is_inside_tree():
		get_viewport().canvas_transform = canvas_xform(center(), zoom, view_size())


## Desliza o offset até off (enquadramento do encontro).
func slide_to(off: Vector2) -> void:
	if _tween:
		_tween.kill()
	if not is_inside_tree():
		offset = off
		return
	_tween = create_tween()
	_tween.tween_property(self, ^"offset", off, CameraConfig.FRAME_TWEEN_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Ao sair da cena (ex.: MENU), desfaz a projeção para a próxima cena não herdar (QA M2 G1).
func _exit_tree() -> void:
	if _tween:
		_tween.kill()
	get_viewport().canvas_transform = Transform2D.IDENTITY
