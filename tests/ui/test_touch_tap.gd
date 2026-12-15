extends "res://tests/test_case.gd"
## T-122 (L2 do QA M7): no toque, só um toque curto sobre o infectado abre a luta; um arrasto
## que começa nele vira joystick e não abre nada.


class Room extends "res://src/match/test_room.gd":
	var infected: Array = []

	func infected_list() -> Array:
		return infected.filter(func(e): return is_instance_valid(e) and e.hp > 0)

	func interactables() -> Array:
		return []

	func has_los(_a: Vector2, _b: Vector2) -> bool:
		return true

	func is_lit(_p: Vector2) -> bool:
		return true

	func player_lit() -> bool:
		return true

	func emit_noise(_o: Vector2, _r: float, _s: Node) -> void:
		pass

	func move_actor(_a: Node2D, to: Vector2) -> Vector2:
		return to


## Fora da árvore não há câmera: a tela é o próprio mundo.
class Ui extends GameUi:
	func screen_to_world(p: Vector2) -> Vector2:
		return p


var data := CombatData.load_default()
var room: Room
var ui: Ui
var touch: Control
var enemy: Infected
var nodes: Array = []


func _setup() -> void:
	room = Room.new()
	room.hud = null
	var p := Player.new()
	p._ready()
	p.setup(data)
	p.position = Vector2(100, 100)
	p.room = room
	room.player = p
	var tc := TurnController.new()
	tc.animate = false
	tc.rng.seed = 5
	tc.setup(room, p, data)
	room.turn = tc
	enemy = Infected.new()
	enemy.kind = &"common"
	enemy.position = Vector2(160, 100)
	enemy._ready()
	enemy.setup(data["enemies"]["common"])
	room.infected.append(enemy)
	ui = Ui.new()
	ui.bind(room)
	touch = load("res://src/ui/touch_controls.gd").new()
	touch.ui = ui
	nodes.append_array([room, p, tc, enemy, ui, touch])


func _teardown() -> void:
	touch.release_all()
	for n in nodes:
		if is_instance_valid(n):
			n.free()
	nodes.clear()


func _press(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = pos
	ev.pressed = pressed
	touch._on_touch(ev)


func _drag(pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = 0
	ev.position = pos
	touch._on_drag(ev)


func test_has_tap_target_has_no_side_effect() -> void:
	_setup()
	assert_true(touch.has_tap_target(enemy.position), "infectado perto é alvo")
	assert_false(room.turn.active, "só perguntar não abre a luta")
	assert_false(touch.has_tap_target(Vector2(60, 160)), "ponto vazio")
	_teardown()


func test_drag_over_infected_becomes_stick_without_fight() -> void:
	_setup()
	_press(enemy.position, true)
	assert_false(room.turn.active, "encostar não abre a luta")
	assert_eq(touch.tap.index, 0, "espera soltar")
	_drag(enemy.position + Vector2(touch.TAP_SLOP + 4, 0))
	assert_true(touch.left.active, "arrastou: virou joystick")
	assert_eq(touch.tap.index, -1)
	_press(enemy.position + Vector2(touch.TAP_SLOP + 4, 0), false)
	assert_false(room.turn.active, "soltar o arrasto não abre a luta")
	_teardown()


func test_short_tap_on_infected_opens_fight() -> void:
	_setup()
	_press(enemy.position, true)
	_drag(enemy.position + Vector2(touch.TAP_SLOP - 2, 0))
	assert_false(touch.left.active, "dentro da folga: ainda é toque")
	_press(enemy.position + Vector2(touch.TAP_SLOP - 2, 0), false)
	assert_true(room.turn.active, "toque curto abre a luta")
	assert_eq(room.turn.kind, &"surprise")
	assert_eq(ui.target, enemy, "e mira nele")
	_teardown()
