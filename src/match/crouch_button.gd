class_name CrouchButton
extends Control
## T-100: botão de toque AGACHAR na exploração (alterna Player.set_crouch). Fica numa CanvasLayer
## própria no fim da raiz (attach): recebe o toque antes dos controles de toque da GameUi, que
## consomem todos os toques. Só aparece no modo toque, fora da luta, vivo e sem leitura aberta.
## Posição: à esquerda do botão ARMA (coluna livre da exploração). Texto: chave "act.crouch"
## da interface (sem ela, AGACHAR).

const LAYER := 6
const LABEL_KEY := "act.crouch"
const LABEL_FALLBACK := "AGACHAR"
const BG := Color(0.05, 0.05, 0.07, 0.62)
const BG_ON := Color(0.25, 0.22, 0.18, 0.8)
const EDGE := Color(0.85, 0.82, 0.72, 0.75)
const EDGE_ON := Color(0.6, 0.9, 1.0, 0.9)
const TEXT := Color(0.95, 0.92, 0.84)

## Mundo (player, ui: GameUi).
var world: Node = null
var _touch := -1  # índice do toque que apertou o botão


## Cria a camada com o botão no fim da raiz; some junto com o mundo. Retorna o botão.
static func attach(p_world: Node) -> CrouchButton:
	var layer := CanvasLayer.new()
	layer.name = "CrouchButtonLayer"
	layer.layer = LAYER
	var b := CrouchButton.new()
	b.world = p_world
	layer.add_child(b)
	p_world.get_tree().root.add_child.call_deferred(layer)
	p_world.tree_exiting.connect(layer.queue_free)
	return b


## Retângulo do botão na tela: à esquerda do ARMA da exploração.
static func button_rect(size: Vector2, safe := Vector4.ZERO) -> Rect2:
	var weapon: Rect2 = LoadoutUi.explore_rects(size, safe)[&"weapon"]
	return Rect2(weapon.position - Vector2(weapon.size.x + LoadoutUi.BTN_GAP, 0), weapon.size)


static func label() -> String:
	var t := UiText.t(LABEL_KEY)
	return LABEL_FALLBACK if t == LABEL_KEY else t


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ui() -> Node:
	return world.get(&"ui") if world != null and is_instance_valid(world) else null


## Aparece agora: toque, exploração, vivo e sem leitura.
func shown() -> bool:
	var ui := _ui()
	if ui == null or not bool(ui.get(&"touch_mode")) or not ui.is_bound():
		return false
	var p: Player = world.player
	return p != null and p.hp > 0 and not p.in_turn and not ui.in_turn() and not ui.is_dead() \
		and not ui.is_reading()


func rect() -> Rect2:
	var ui := _ui()
	var safe: Vector4 = ui.safe if ui != null else Vector4.ZERO
	return button_rect(get_viewport_rect().size, safe)


func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	if event.index == _touch:
		if event is InputEventScreenTouch and not event.pressed:
			_touch = -1
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch and event.pressed and shown() and rect().grow(2).has_point(event.position):
		_touch = event.index
		world.player.toggle_crouch()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not shown():
		return
	var r := rect()
	var on: bool = world.player.crouching
	draw_rect(r, BG_ON if on else BG)
	draw_rect(r, EDGE_ON if on else EDGE, false, 1.0)
	PixelFont.draw_centered(self, r.get_center().x, r.get_center().y - 4, label(), TEXT)
