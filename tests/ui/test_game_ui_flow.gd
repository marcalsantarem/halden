extends "res://tests/test_case.gd"
## GameUi ligada a um TurnController real e a uma sala dublê: as entradas viram as ações certas.


## Sala dublê: mundo com luz, sem paredes; expõe turn e player como a sala de teste.
class FakeRoom extends RefCounted:
	var turn: TurnController
	var player: Player
	var infected: Array = []
	var lit := true

	func has_los(_a: Vector2, _b: Vector2) -> bool:
		return true

	func is_lit(_p: Vector2) -> bool:
		return lit

	func player_lit() -> bool:
		return lit

	func emit_noise(origin: Vector2, radius: float, source: Node) -> void:
		for e in infected:
			if is_instance_valid(e) and e != source:
				e.hear(origin, radius, source)

	func move_actor(_a: Node2D, to: Vector2) -> Vector2:
		return to

	func infected_list() -> Array:
		return infected.filter(func(e): return is_instance_valid(e) and e.hp > 0)

	func infected_at(point: Vector2, pick_px := 12.0) -> Node2D:
		for e in infected_list():
			if e.global_position.distance_to(point) <= pick_px:
				return e
		return null

	func set_frozen(f: bool) -> void:
		for e in infected_list():
			e.in_turn = f


var data := CombatData.load_default()
var room := FakeRoom.new()
var ui: GameUi
var nodes: Array = []


func _setup() -> void:
	var p := Player.new()
	p._ready()
	p.setup(data)
	room.player = p
	var tc := TurnController.new()
	tc.animate = false
	tc.rng.seed = 3
	tc.setup(room, p, data)
	room.turn = tc
	ui = GameUi.new()
	ui.bind(room)
	nodes.append_array([p, tc, ui])


func _enemy(kind: StringName, pos: Vector2) -> Infected:
	var e := Infected.new()
	e.kind = kind
	e.position = pos
	e._ready()
	e.setup(data["enemies"][String(kind)])
	room.infected.append(e)
	nodes.append(e)
	return e


func _teardown() -> void:
	for n in nodes:
		if is_instance_valid(n):
			n.free()
	nodes.clear()
	room.infected.clear()


func test_start_selects_nearest_and_shows_kind() -> void:
	_setup()
	var far := _enemy(&"common", Vector2(150, 0))
	var near := _enemy(&"common", Vector2(80, 0))
	room.turn.start(&"contact", [far, near])
	assert_eq(ui.valid_target(), near, "alvo inicial: o mais perto")
	assert_eq(ui.start_kind, &"contact")
	assert_true(ui.start_t > 0.0)
	ui.cycle_target()
	assert_eq(ui.valid_target(), far, "Tab alterna")
	_teardown()


func test_shoot_button_uses_selected_target() -> void:
	_setup()
	var a := _enemy(&"common", Vector2(80, 0))
	var b := _enemy(&"common", Vector2(0, 90))
	room.turn.start(&"contact", [a, b])
	ui.select(b)
	var mag := room.player.mag
	ui.act(&"shoot")
	assert_eq(room.player.mag, mag - 1, "atirou")
	assert_true(b.shot_by_player, "no alvo escolhido")
	assert_false(a.shot_by_player)
	assert_false(ui.messages.visible_text().is_empty(), "mensagem do resultado")
	_teardown()


func test_unavailable_action_does_nothing() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(80, 0))
	room.turn.start(&"contact", [e])
	var round_before := room.turn.round_num
	ui.act(&"reload")  # tambor cheio
	assert_eq(room.turn.round_num, round_before, "não gastou a rodada")
	assert_true(ui.messages.visible_text().contains(UiText.t("act.reload")))
	_teardown()


func test_use_pushes_near_enemy() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(30, 0))
	room.turn.start(&"contact", [e])
	var stamina := room.player.stamina
	ui.act(&"use")
	assert_true(room.player.stamina < stamina, "empurrar gastou fôlego")
	assert_true(e.global_position.x > 30.0, "afastou")
	_teardown()


func test_retreat_from_ghost() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(150, 0))
	room.turn.start(&"contact", [e])
	ui.confirm_retreat(Vector2(-200, 0))
	assert_eq(room.player.global_position, Vector2(-48, 0), "recua até 48 px na direção do fantasma")
	assert_false(ui.ghost_active)
	_teardown()


func test_flashlight_turns_off_then_on_at_target() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(0, 80))
	room.turn.start(&"contact", [e])
	assert_true(room.player.flashlight_on)
	ui.act(&"flashlight")
	assert_false(room.player.flashlight_on, "acesa: apaga")
	ui.act(&"flashlight")
	assert_true(room.player.flashlight_on, "apagada: acende no alvo")
	assert_true(absf(room.player.aim_angle - PI / 2.0) < 0.01, "apontada para o alvo")
	_teardown()


func test_reinforcement_warning() -> void:
	_setup()
	var a := _enemy(&"common", Vector2(80, 0))
	room.turn.start(&"contact", [a])
	var b := _enemy(&"common", Vector2(-150, 0))
	room.turn.participants.append(b)  # entrou na luta pelo barulho
	ui._on_turn_changed(&"player")
	assert_true(ui.reinforce_t > 0.0, "avisa reforço")
	_teardown()


func test_intent_only_when_lit() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(80, 0))
	room.turn.start(&"contact", [e])
	assert_eq(ui.intent_of(e), &"advance", "iluminado: mostra a intenção")
	room.lit = false
	assert_eq(ui.intent_of(e), &"", "no escuro: sem ícone")
	_teardown()


func test_end_clears_target_and_shows_result() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(80, 0))
	room.turn.start(&"contact", [e])
	room.player.stamina = 4.0
	ui.act(&"flee")
	assert_false(room.turn.active)
	assert_eq(ui.valid_target(), null)
	ui.messages.tick(5.0)
	assert_eq(ui.messages.visible_text(), CombatUiLogic.end_text(&"fled"))
	_teardown()
