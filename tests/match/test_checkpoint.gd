extends "res://tests/test_case.gd"
## Checkpoint automático (T-024, decisão 22): salvar ao entrar, continuar do último,
## mortos ficam mortos, retrato só com tipos de JSON.


class Room extends "res://src/match/test_room.gd":
	var infected: Array = []
	var cps: Array = []
	var spawned: Array = []

	func infected_list() -> Array:
		return infected.filter(func(e): return is_instance_valid(e) and e.hp > 0)

	func checkpoints() -> Array:
		return cps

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

	func set_frozen(_f: bool) -> void:
		pass

	func respawn_infected(info: Dictionary) -> Infected:
		var e := Infected.new()
		e.name = String(info["id"])
		e.kind = StringName(info["kind"])
		e._ready()
		e.setup(data["enemies"][String(e.kind)])
		infected.append(e)
		spawned.append(e)
		return e


var data := CombatData.load_default()
var room: Room
var nodes: Array = []
var got: Array = []


func _setup() -> void:
	room = Room.new()
	room.hud = null
	room.data = data
	var p := Player.new()
	p._ready()
	p.setup(data)
	p.position = Vector2(100, 100)
	p.room = room
	room.player = p
	var tc := TurnController.new()
	tc.animate = false
	tc.setup(room, p, data)
	room.turn = tc
	room.checkpoint_reached.connect(func(id): got.append(id))
	nodes.append_array([room, p, tc])
	room.cps = [_cp(&"start", Vector2(100, 100)), _cp(&"hall", Vector2(400, 100))]


func _cp(id: StringName, pos: Vector2) -> Checkpoint:
	var c := Checkpoint.new()
	c.id = id
	c.position = pos
	c._ready()
	nodes.append(c)
	return c


func _enemy(n: String, pos: Vector2) -> Infected:
	var e := Infected.new()
	e.name = n
	e.position = pos
	e._ready()
	e.setup(data["enemies"]["common"])
	room.infected.append(e)
	nodes.append(e)
	return e


func _teardown() -> void:
	for e in room.spawned:
		nodes.append(e)
	for n in nodes:
		if is_instance_valid(n):
			n.free()
	nodes.clear()


func _run(fn: Callable) -> void:
	_setup()
	fn.call()
	_teardown()


func test_enter_saves_once_and_signals() -> void:
	_run(func():
		room.check_checkpoints()
		assert_eq(got, [&"start"])
		assert_true(room.has_checkpoint())
		room.check_checkpoints()
		assert_eq(got.size(), 1, "só salva uma vez")
		room.player.position = Vector2(250, 100)
		room.check_checkpoints()
		assert_eq(got.size(), 1, "fora da área")
		room.player.position = Vector2(405, 95)
		room.check_checkpoints()
		assert_eq(got, [&"start", &"hall"])
		assert_eq(room.checkpoint["checkpoint"], "hall"))


func test_no_checkpoint_continue_false() -> void:
	_run(func():
		assert_false(room.continue_from_checkpoint())
		room.player.hp = 0
		room.check_checkpoints()
		assert_false(room.has_checkpoint(), "morto não salva"))


func test_continue_restores_player() -> void:
	_run(func():
		var p: Player = room.player
		p.hp = 70
		p.mag = 4
		p.reserve = 10
		p.bandages = 1
		p.flashlight_on = false
		room.save_checkpoint(&"start")
		p.hp = 0
		p.fall()
		p.mag = 0
		p.reserve = 0
		p.bandages = 0
		p.medkits = 0
		p.flashlight_on = true
		p.position = Vector2(300, 300)
		assert_true(room.continue_from_checkpoint())
		assert_eq(p.hp, 70)
		assert_eq(p.mag, 4)
		assert_eq(p.reserve, 10)
		assert_eq(p.bandages, 1)
		assert_eq(p.medkits, 1)
		assert_false(p.flashlight_on)
		assert_eq(p.position, Vector2(100, 100))
		assert_false(p.fallen))


func test_dead_stay_dead_and_later_kills_return() -> void:
	_run(func():
		var a := _enemy("A", Vector2(200, 200))
		var b := _enemy("B", Vector2(260, 200))
		a.knock_down()  # morto antes do checkpoint
		b.hp = 12
		room.save_checkpoint(&"start")
		b.position = Vector2(110, 110)
		b.chase(room.player.position)
		b.knock_down()  # morto depois
		assert_true(room.continue_from_checkpoint())
		var alive := room.infected_list()
		assert_eq(alive.size(), 1)
		var nb: Infected = alive[0]
		assert_eq(String(nb.name), "B")
		assert_eq(nb.hp, 12)
		assert_eq(nb.position, Vector2(260, 200))
		assert_false(nb.is_alert(), "volta calmo"))


func test_continue_resets_later_checkpoints_and_ends_turn() -> void:
	_run(func():
		var e := _enemy("A", Vector2(150, 100))
		room.check_checkpoints()
		var first := room.checkpoint
		room.player.position = Vector2(400, 100)
		room.check_checkpoints()
		assert_true(room.cps[1].reached)
		room.checkpoint = first  # como se tivesse morrido antes do meio
		room.turn.start(&"contact", [e])
		assert_true(room.turn.active)
		assert_true(room.continue_from_checkpoint())
		assert_false(room.turn.active)
		assert_true(room.cps[0].reached)
		assert_false(room.cps[1].reached, "o do meio vale de novo")
		room.player.position = Vector2(400, 100)
		room.check_checkpoints()
		assert_eq(got, [&"start", &"hall", &"hall"]))


func test_snapshot_survives_json() -> void:
	_run(func():
		_enemy("A", Vector2(200, 200))
		room.player.hp = 55
		var snap := room.save_checkpoint(&"start")
		var back = JSON.parse_string(JSON.stringify(snap))
		assert_true(back is Dictionary)
		room.player.hp = 1
		room.player.dir8 = 6
		room.checkpoint = back
		room.continue_from_checkpoint()
		assert_eq(room.player.hp, 55)
		assert_true(room.player.dir8 is int and room.player.dir8 == 2, "direção volta como int")
		if "weapons" in room.player:
			assert_eq(typeof(room.player.weapons), TYPE_ARRAY)
			assert_true(room.player.weapons.is_empty() or room.player.weapons[0] is StringName)
		assert_eq(room.infected_list().size(), 1))


func test_old_save_with_removed_fields_loads() -> void:
	_run(func():
		room.player.hp = 60
		var snap := room.save_checkpoint(&"start")
		assert_eq((snap["player"] as Dictionary).size(), SaveState.PLAYER_PROPS.size() + 2, "só os campos atuais (+ pos e items)")
		# Save de antes da decisão 39: campos que saíram do jogador são ignorados.
		snap["player"]["old_meter"] = 1.5
		snap["player"]["old_flag"] = true
		room.player.hp = 1
		room.checkpoint = snap
		assert_true(room.continue_from_checkpoint())
		assert_eq(room.player.hp, 60))
