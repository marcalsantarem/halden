extends "res://tests/test_case.gd"
## T-100: furtividade na campanha. Agachar (lento, silencioso, tecla C), visão em cone dos
## infectados do mapa (olhar, escuro, agachado, paredes), alerta → investigar → perseguir,
## ruído do tiro (onda de 200 px) e falas do primeiro grupo (marco "grupo").


class Room extends "res://src/match/test_room.gd":
	var infected: Array = []
	var wall := false  # true: parede entre todos (sem linha de visão)
	var lit := false

	func infected_list() -> Array:
		return infected.filter(func(e): return is_instance_valid(e) and e.hp > 0)

	func checkpoints() -> Array:
		return []

	func has_los(_a: Vector2, _b: Vector2) -> bool:
		return not wall

	func is_lit(_p: Vector2) -> bool:
		return lit

	func player_lit() -> bool:
		return lit

	## Sem árvore: avisa os infectados direto (como NoiseEmitter.broadcast).
	func emit_noise(o: Vector2, r: float, s: Node) -> void:
		for e in infected_list():
			e.hear(o, r, s)

	func move_actor(_a: Node2D, to: Vector2) -> Vector2:
		return to

	func set_frozen(f: bool) -> void:
		for e in infected_list():
			e.in_turn = f


class Turn:
	var active := false


class World extends Node:
	var player: Player
	var turn := Turn.new()
	var infected: Array = []
	var lines: Array = []
	var los := true

	func infected_list() -> Array:
		return infected.filter(func(e): return is_instance_valid(e) and e.hp > 0)

	func has_los(_a: Vector2, _b: Vector2) -> bool:
		return los

	func is_reading() -> bool:
		return false

	func show_line(key: String) -> void:
		lines.append(key)


## T-107: linha de visão pelos blocos sólidos de um mapa de verdade (amostra a cada 2 px).
class MapWorld extends World:
	var rects: Array[Rect2] = []

	func has_los(a: Vector2, b: Vector2) -> bool:
		var n := maxi(1, int(a.distance_to(b) / 2.0))
		for i in n + 1:
			var q := a.lerp(b, float(i) / n)
			for r in rects:
				if r.has_point(q):
					return false
		return true


var data := CombatData.load_default()
var nodes: Array = []


func _teardown() -> void:
	for n in nodes:
		if is_instance_valid(n):
			n.free()
	nodes.clear()


func _player(loadout := "resources") -> Player:
	var p := Player.new()
	p._ready()
	p.setup(data, loadout)
	nodes.append(p)
	return p


func _room() -> Room:
	var room := Room.new()
	room.hud = null
	room.data = data
	room.night = false
	var p := _player()
	p.room = room
	room.player = p
	var tc := TurnController.new()
	tc.animate = false
	tc.rng.seed = 7
	tc.setup(room, p, data)
	room.turn = tc
	nodes.append_array([room, tc])
	return room


## Comum do mapa (visão em cone), olhando para look.
func _common(room: Room, pos: Vector2, look := Vector2.RIGHT) -> Infected:
	var e := Infected.new()
	e.kind = &"common"
	e.rest_state = Infected.State.IDLE
	e.position = pos
	e.sight_cone = true
	e._ready()
	e.room = room
	e.setup(Infected.stats_for(data["enemies"], e.kind))
	e.look = look
	room.infected.append(e)
	nodes.append(e)
	return e


# --- Agachar ---

func test_crouch_slow_silent_and_key() -> void:
	var p := _player()
	assert_true(InputMap.has_action(Player.CROUCH_ACTION), "ação crouch criada")
	var ev: InputEvent = InputMap.action_get_events(Player.CROUCH_ACTION)[0]
	assert_eq((ev as InputEventKey).physical_keycode, KEY_C, "tecla C")
	assert_eq(p.move_speed(), Player.WALK_SPEED)
	assert_true(p.set_crouch(true))
	assert_true(p.move_speed() < Player.WALK_SPEED, "agachado anda devagar")
	assert_eq(p.footstep_noise(), 0.0, "agachado: sem barulho")
	assert_eq(p.sprite.scale, Vector2.ONE, "T-116: com animação de agachar, sem achatar")
	assert_false(p.toggle_crouch(), "alterna")
	assert_eq(p.sprite.scale, Vector2.ONE)
	assert_eq(p.footstep_noise(), 0.0, "andar: sem barulho")
	p.running = true
	assert_eq(p.footstep_noise(), NoiseEmitter.RUN_STEP_PX, "correr faz barulho")
	assert_eq(p.move_speed(), Player.RUN_SPEED)
	p.running = false
	var a := InputEventAction.new()
	a.action = Player.CROUCH_ACTION
	a.pressed = true
	p._unhandled_input(a)
	assert_true(p.crouching, "tecla agacha")
	p.in_turn = true
	p._unhandled_input(a)
	assert_true(p.crouching, "no turno a tecla é Ficar quieto")
	p.in_turn = false
	p.set_crouch(false)
	p.in_turn = true
	assert_false(p.set_crouch(true), "não agacha na luta")
	_teardown()


# --- Visão em cone ---

func test_sight_cone_static() -> void:
	var o := Vector2.ZERO
	assert_true(Perception.sees(o, Vector2.RIGHT, Vector2(140, 0), true, false, false), "à frente, de dia")
	assert_false(Perception.sees(o, Vector2.RIGHT, Vector2(140, 0), false, false, false), "parede no meio")
	assert_false(Perception.sees(o, Vector2.RIGHT, Vector2(-60, 0), true, false, false), "atrás")
	assert_false(Perception.sees(o, Vector2.RIGHT, Vector2(0, 80), true, false, false), "de lado, fora do cone")
	assert_true(Perception.sees(o, Vector2.RIGHT, Vector2(-15, 0), true, false, false), "colado: sente em volta")
	assert_false(Perception.sees(o, Vector2.RIGHT, Vector2(-15, 0), true, false, true), "agachado: só mais perto")
	assert_false(Perception.sees(o, Vector2.RIGHT, Vector2(100, 0), true, false, true), "agachado: alcance menor")
	assert_false(Perception.sees(o, Vector2.RIGHT, Vector2(100, 0), true, true, false), "escuro: alcance menor")
	assert_true(Perception.sight_reach(true, true) < Perception.sight_reach(true, false))
	assert_true(Perception.sight_reach(false, true) < Perception.SIGHT_PX)


func test_seen_alert_investigate_then_chase() -> void:
	var room := _room()
	var e := _common(room, Vector2.ZERO)
	var reasons: Array = []
	e.alerted.connect(func(_i, r): reasons.append(r))
	room.player.position = Vector2(120, 0)
	e._perceive(room.player, 0.1)
	assert_eq(e.state, Infected.State.INVESTIGATE, "viu: vai investigar")
	assert_true(e.is_alert())
	assert_false(e.is_chasing(), "ainda não persegue (sem turno)")
	assert_eq(e.target_point, Vector2(120, 0))
	assert_eq(reasons, [&"seen"])
	e._perceive(room.player, Perception.CONFIRM_S)
	assert_true(e.is_chasing(), "investigando e vendo: persegue")
	assert_eq(reasons, [&"seen", &"chase"])
	_teardown()


func test_wall_back_dark_and_crouch_hide() -> void:
	var room := _room()
	var e := _common(room, Vector2.ZERO)
	room.player.position = Vector2(120, 0)
	room.wall = true
	e._perceive(room.player, 0.1)
	assert_eq(e.state, Infected.State.IDLE, "atrás de parede/prédio: não vê")
	room.wall = false
	e.look = Vector2.LEFT
	e._perceive(room.player, 0.1)
	assert_eq(e.state, Infected.State.IDLE, "de costas: não vê")
	e.look = Vector2.RIGHT
	room.player.position = Vector2(100, 0)
	room.player.set_crouch(true)
	e._perceive(room.player, 0.1)
	assert_eq(e.state, Infected.State.IDLE, "agachado a 100 px: não vê")
	room.player.set_crouch(false)
	room.night = true
	room.lit = false
	e._perceive(room.player, 0.1)
	assert_eq(e.state, Infected.State.IDLE, "noite sem luz a 100 px: não vê")
	room.lit = true
	e._perceive(room.player, 0.1)
	assert_eq(e.state, Infected.State.INVESTIGATE, "com a lanterna: vê")
	_teardown()


func test_test_room_infected_keeps_old_perception() -> void:
	var room := _room()
	var e := _common(room, Vector2.ZERO, Vector2.LEFT)
	e.sight_cone = false
	room.player.position = Vector2(30, 0)
	e._perceive(room.player, 0.1)
	assert_true(e.is_chasing(), "sala de teste: proximidade, sem cone")
	_teardown()


func test_campaign_spawn_uses_cone() -> void:
	var f := CampaignEnemies.new()
	var holder := Node2D.new()
	nodes.append_array([f, holder])
	var made := f.spawn([{"id": "c1", "tipo": "comum", "celula": [2, 2], "dir": "w", "estado": "parado"}], holder)
	assert_eq(made.size(), 1)
	assert_true(made[0].sight_cone, "inimigo do mapa vê em cone")
	_teardown()


# --- Ruído ---

func test_shot_noise_wakes_far_common_through_walls() -> void:
	var room := _room()
	var near := _common(room, Vector2(-190, 0), Vector2.LEFT)  # de costas, atrás de parede
	var far := _common(room, Vector2(-260, 0), Vector2.LEFT)
	room.wall = true
	var heard: Array = []
	near.alerted.connect(func(_i, r): heard.append(r))
	var r := room.explore_shoot(Vector2(0, -150))
	assert_eq(far.state, Infected.State.IDLE, "além de 200 px não ouve")
	assert_eq(heard, [&"heard"], "ouviu: aviso")
	assert_true(near.is_alert(), "tiro: onda de %d px" % NoiseEmitter.SHOT_PX)
	assert_eq(near.target_point, room.player.global_position, "vai ao barulho")
	assert_eq(r, &"encounter", "alerta a até 200 px abre a luta")
	_teardown()


func test_run_noise_but_not_crouch() -> void:
	var room := _room()
	var e := _common(room, Vector2(80, 0), Vector2.RIGHT)
	room.player.set_crouch(true)
	if room.player.footstep_noise() > 0.0:
		room.emit_noise(room.player.position, room.player.footstep_noise(), room.player)
	assert_false(e.is_alert(), "agachado: silencioso")
	room.player.running = true
	room.emit_noise(room.player.position, room.player.footstep_noise(), room.player)
	assert_eq(e.state, Infected.State.INVESTIGATE, "correndo: ouve e investiga")
	_teardown()


# --- Falas do grupo ---

func _group(w: World) -> GroupLines:
	var g := GroupLines.new()
	g.world = w
	g.cell = 16.0
	g.point = Vector2(320, 0)
	g.members = ["g1", "g2"] as Array[String]
	nodes.append(g)
	return g


func _world() -> World:
	var w := World.new()
	w.player = _player("start_act1")
	nodes.append(w)
	for id in ["g1", "g2"]:
		var e := Infected.new()
		e.name = id
		e.position = Vector2(320, 0) if id == "g1" else Vector2(336, 16)  # perto do marco
		e.state = Infected.State.IDLE
		w.infected.append(e)
		nodes.append(e)
	return w


func test_group_members_from_map_list() -> void:
	var list := [
		{"id": "a", "tipo": "comum", "celula": [10, 10]},
		{"id": "b", "tipo": "comum", "celula": [14, 12]},
		{"id": "c", "tipo": "comum", "celula": [40, 10]},
		{"id": "f", "tipo": "ferido", "celula": [10, 11]},
	]
	assert_eq(GroupLines.members_near(CampaignEnemies.cell_point([10, 10], 16.0), list, 16.0), ["a", "b"] as Array[String])
	var m := WorldMap.load_file("res://data/mundo/ruas.json")
	var g := GroupLines.from_map(m, CampaignEnemies.read_list("res://data/mundo/ruas.json"))
	assert_not_null(g, "ruas.json tem o marco grupo")
	if g:
		assert_false(g.members.is_empty(), "grupo com comuns perto do marco")
		nodes.append(g)
	_teardown()


func test_group_lines_see_then_pass_once_and_saved() -> void:
	var w := _world()
	var g := _group(w)
	w.player.position = Vector2(0, 0)
	assert_eq(g.tick(), "", "longe")
	w.player.position = Vector2(220, 0)
	w.los = false
	assert_eq(g.tick(), "", "sem linha de visão")
	w.los = true
	assert_eq(g.tick(), GroupLines.LINE_SEE)
	assert_eq(g.tick(), "", "uma vez; ainda não contornou")
	w.player.position = Vector2(320 + 16 * 7, 40)
	w.infected[0].state = Infected.State.INVESTIGATE
	assert_eq(g.tick(), "", "alguém do grupo alerta: não contornou")
	w.infected[0].state = Infected.State.IDLE
	assert_eq(g.tick(), GroupLines.LINE_AFTER, "passou do grupo")
	assert_eq(g.tick(), "")
	assert_eq(w.lines, [GroupLines.LINE_SEE, GroupLines.LINE_AFTER])
	var g2 := _group(w)
	g2.apply_state(g.state())
	w.player.position = Vector2(220, 0)
	assert_eq(g2.tick(), "", "salvo: não repete")
	var g3 := _group(w)
	g3.apply_state({"ver": true, "de": SaveState.vec(Vector2(220, 0))})
	w.player.position = Vector2(320 + 16 * 7, 0)
	assert_eq(g3.tick(), GroupLines.LINE_AFTER, "save com só a primeira: falta a segunda")
	_teardown()


func test_group_defeated_line() -> void:
	var w := _world()
	var g := _group(w)
	w.player.position = Vector2(250, 0)
	assert_eq(g.tick(), GroupLines.LINE_SEE)
	w.turn.active = true
	for e in w.infected:
		e.hp = 0
	assert_eq(g.tick(), "", "na luta não fala")
	w.turn.active = false
	assert_eq(g.tick(), GroupLines.LINE_AFTER, "grupo derrotado")
	_teardown()


func test_group_dead_before_seen_no_lines() -> void:
	var w := _world()
	var g := _group(w)
	for e in w.infected:
		e.hp = 0
	w.player.position = Vector2(300, 0)
	assert_eq(g.tick(), "", "sem ninguém do grupo: não fala")
	_teardown()


## T-107 (K1 do qa-M6): vindo pela rua do oeste (entrada do posto) até o marco, a fala sai antes
## de qualquer um do grupo poder ver o jogador, mesmo em pé, de dia e com luz (maior alcance).
func test_group_line_before_any_member_sees() -> void:
	var path := "res://data/mundo/ruas.json"
	var m := WorldMap.load_file(path)
	var list := CampaignEnemies.read_list(path)
	var w := MapWorld.new()
	w.rects = m.solid_rects()
	w.player = _player("start_act1")
	nodes.append(w)
	var g := GroupLines.from_map(m, list)
	assert_not_null(g)
	if g == null:
		_teardown()
		return
	g.world = w
	nodes.append(g)
	for d in list:
		if not g.members.has(String(d["id"])):
			continue
		var e := Infected.new()
		e.name = String(d["id"])
		e.position = CampaignEnemies.cell_point(d["celula"], m.cell)
		e.look = IsoMath.dir8_world(WorldMap.DIR_NAMES.find(String(d.get("dir", "s"))))
		w.infected.append(e)
		nodes.append(e)
	var from := m.entry_point("posto")
	var to := g.point
	var fired := -1.0
	var seen := -1.0
	var x := from.x
	while x <= to.x and seen < 0.0:
		var p := Vector2(x, from.y)
		w.player.position = p
		if fired < 0.0 and g.tick() == GroupLines.LINE_SEE:
			fired = x
		for e in w.infected:
			if Perception.sees(e.position, e.look, p, w.has_los(e.position, p), false, false):
				seen = x
				break
		x += 2.0
	assert_true(fired >= 0.0, "a fala sai no caminho")
	assert_true(seen >= 0.0, "alguém do grupo acaba vendo (o teste anda até lá)")
	assert_true(fired >= 0.0 and fired < seen - 16.0,
		"fala (x=%.0f) antes de ser visto (x=%.0f)" % [fired, seen])
	# Agachado o alcance é menor: a fala sai ainda mais cedo em relação à visão.
	assert_true(Perception.sight_reach(false, true) < GroupLines.WATCH_PX)
	_teardown()
