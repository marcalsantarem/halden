extends "res://tests/test_case.gd"
## Sala de teste fora da árvore (mundo dublê): tiro pelo joystick, toque/mira no infectado e
## interação por perto (T-011).


class Room extends "res://src/match/test_room.gd":
	var infected: Array = []
	var items: Array = []
	var walls := false  # true: nada tem linha de visão

	func infected_list() -> Array:
		return infected.filter(func(e): return is_instance_valid(e) and e.hp > 0)

	func interactables() -> Array:
		return items

	func has_los(_a: Vector2, _b: Vector2) -> bool:
		return not walls

	func is_lit(_p: Vector2) -> bool:
		return true

	func player_lit() -> bool:
		return true

	func emit_noise(origin: Vector2, radius: float, source: Node) -> void:
		for e in infected_list():
			if e != source:
				e.hear(origin, radius, source)

	func move_actor(_a: Node2D, to: Vector2) -> Vector2:
		return to


class Lever extends Node2D:
	var used := 0

	func interact(_p: Node) -> void:
		used += 1


var data := CombatData.load_default()
var room: Room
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
	nodes.append_array([room, p, tc])


func _enemy(pos: Vector2) -> Infected:
	var e := Infected.new()
	e.kind = &"common"
	e.position = pos
	e._ready()
	e.setup(data["enemies"]["common"])
	room.infected.append(e)
	nodes.append(e)
	return e


func _teardown() -> void:
	for n in nodes:
		if is_instance_valid(n):
			n.free()
	nodes.clear()


func test_aim_assist_cone_range_and_los() -> void:
	_setup()
	var e := _enemy(Vector2(180, 110))  # ~7° abaixo da direita, 80 px
	assert_eq(room.aim_assist(Vector2.RIGHT), e, "dentro do cone")
	assert_eq(room.aim_assist(Vector2.UP), null, "fora do cone")
	room.walls = true
	assert_eq(room.aim_assist(Vector2.RIGHT), null, "parede no meio")
	room.walls = false
	e.position = Vector2(340, 100)
	assert_eq(room.aim_assist(Vector2.RIGHT), null, "além de 200 px")
	_teardown()


func test_stick_shot_at_infected_opens_encounter_and_fires() -> void:
	_setup()
	var e := _enemy(Vector2(170, 104))
	var mag: int = room.player.mag
	# O joystick dá a direção na tela: a do infectado (+X no mundo) é a projetada.
	assert_eq(room.explore_shoot_dir(IsoMath.to_screen(Vector2(1, 0.02))), &"encounter")
	assert_true(room.turn.active)
	assert_eq(room.player.mag, mag - 1, "o tiro saiu já no turno")
	assert_true(e.shot_by_player, "no infectado da ajuda de mira")
	_teardown()


func test_stick_shot_in_empty_spends_bullet() -> void:
	_setup()
	var mag: int = room.player.mag
	assert_eq(room.explore_shoot_dir(Vector2.LEFT), &"shot")
	assert_eq(room.player.mag, mag - 1)
	assert_eq(room.explore_shoot_dir(Vector2.ZERO), &"", "sem direção: nada")
	_teardown()


func test_explore_shoot_empty_reloads_then_dry() -> void:
	_setup()
	var p: Player = room.player
	p.mag = 0
	p.reserve = 4
	assert_eq(room.explore_shoot_dir(Vector2.LEFT), &"reload", "tambor vazio com reserva: recarrega")
	assert_eq(p.mag, 4)
	assert_eq(p.reserve, 0)
	p.mag = 0
	assert_eq(room.explore_shoot_dir(Vector2.LEFT), &"dry", "tudo vazio: clique seco")
	assert_eq(p.mag, 0)
	_teardown()


func test_tap_aim_surprise_only_in_range() -> void:
	_setup()
	room.set_combat_mode(TurnController.MODE_SIMPLE)
	var e := _enemy(Vector2(330, 100))
	assert_false(room.explore_aim(e.position, 18.0), "além de 200 px não mira")
	e.position = Vector2(160, 100)
	assert_false(e.is_alert())
	assert_false(room.explore_aim(e.position + Vector2(14, 0)), "mouse: folga de 12 px")
	assert_true(room.explore_aim(e.position + Vector2(14, 0), 18.0), "toque: folga de 18 px")
	assert_eq(room.turn.kind, &"surprise", "não alerta: ataque surpresa")
	assert_false(room.player.aimed, "simples: sem Mirar")
	_teardown()


func test_tap_aim_surprise_classic_counts_as_aimed() -> void:
	_setup()
	assert_true(room.set_combat_mode(TurnController.MODE_CLASSIC))
	var e := _enemy(Vector2(160, 100))
	assert_true(room.explore_aim(e.position, 18.0))
	assert_eq(room.turn.kind, &"surprise")
	assert_true(room.player.aimed, "clássico: 1º tiro já conta como Mirar")
	_teardown()


func test_combat_mode_switch_only_outside_fight() -> void:
	_setup()
	var got: Array = []
	room.combat_mode_changed.connect(func(m): got.append(m))
	assert_eq(room.turn.mode, TurnController.MODE_CLASSIC, "começa no clássico (decisão 26)")
	assert_true(room.toggle_combat_mode())
	assert_eq(room.turn.mode, TurnController.MODE_SIMPLE)
	assert_false(room.set_combat_mode(&"bogus"))
	var e := _enemy(Vector2(160, 100))
	room.explore_aim(e.position, 18.0)
	assert_true(room.turn.active)
	assert_false(room.set_combat_mode(TurnController.MODE_CLASSIC), "na luta não troca")
	assert_eq(room.turn.mode, TurnController.MODE_SIMPLE)
	assert_eq(got, [TurnController.MODE_SIMPLE])
	_teardown()


func test_interactable_near_and_interact() -> void:
	_setup()
	var lever := Lever.new()
	nodes.append(lever)
	room.items.append(lever)
	lever.position = Vector2(140, 100)
	assert_eq(room.interactable_near(), null, "40 px: longe")
	assert_false(room.interact())
	lever.position = Vector2(115, 100)
	assert_eq(room.interactable_near(), lever)
	assert_true(room.interact())
	assert_eq(lever.used, 1)
	room.turn.start(&"contact", [_enemy(Vector2(180, 100))])
	assert_eq(room.interactable_near(), null, "no turno o USAR é empurrar/falar")
	_teardown()


func test_flee_grace_no_reambush() -> void:
	_setup()
	room.data = data
	room.turn.encounter_ended.connect(room._on_encounter_ended)
	var e := _enemy(Vector2(160, 100))  # Médio: antes reabria como emboscada com agarrão
	e.room = room
	e.chase(room.player.position)
	room.begin_encounter(e)
	assert_eq(room.turn.do_action(&"flee").ok, true)
	assert_false(room.turn.active)
	e._physics_process(0.5)
	assert_false(e.is_chasing(), "perdeu o rastro na carência")
	room._physics_process(0.5)
	assert_false(room.turn.active, "sem gatilho na carência")
	room._physics_process(float(data["encounter"]["flee_grace_s"]))
	e.chase(room.player.position)
	room.walls = true  # fora da visão: seria emboscada
	room.begin_encounter(e)
	assert_eq(room.turn.kind, &"contact", "reabre como encontro normal, sem agarrão")
	assert_eq(room.turn.whose, &"player")
	assert_eq(room.player.grabbed_by, null)
	room.turn.abort()
	room._physics_process(float(data["encounter"]["flee_no_ambush_s"]))
	room.begin_encounter(e)
	assert_eq(room.turn.kind, &"ambush", "passada a janela, a regra volta")
	_teardown()
