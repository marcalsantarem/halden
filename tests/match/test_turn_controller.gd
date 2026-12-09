extends "res://tests/test_case.gd"
## Fluxo do TurnController com as regras reais (CombatRules) e um mundo dublê.


## Mundo dublê: tudo com linha de visão, luz configurável, sem paredes.
class FakeWorld extends RefCounted:
	var lit := true
	var noises: Array = []
	var infected: Array = []

	func has_los(_a: Vector2, _b: Vector2) -> bool:
		return true

	func is_lit(_p: Vector2) -> bool:
		return lit

	func player_lit() -> bool:
		return lit

	func emit_noise(origin: Vector2, radius: float, source: Node) -> void:
		noises.append({origin = origin, radius = radius, source = source})
		for e in infected:
			if is_instance_valid(e) and e != source:
				e.hear(origin, radius, source)

	func move_actor(_a: Node2D, to: Vector2) -> Vector2:
		return to

	func infected_list() -> Array:
		return infected.filter(func(e): return is_instance_valid(e) and e.hp > 0)

	func set_frozen(f: bool) -> void:
		for e in infected_list():
			e.in_turn = f


var data := CombatData.load_default()
var world := FakeWorld.new()
var nodes: Array = []
var tc: TurnController
var player: Player
var ended: Array = []


func _setup(seed := 1) -> void:
	player = Player.new()
	player._ready()  # fora da árvore: o runner não roda quadros
	player.setup(data)
	nodes.append(player)
	tc = TurnController.new()
	tc.animate = false
	tc.rng.seed = seed
	tc.setup(world, player, data)
	tc.encounter_ended.connect(func(r): ended.append(r))
	nodes.append(tc)


func _enemy(kind: StringName, pos: Vector2) -> Infected:
	var e := Infected.new()
	e.kind = kind
	e.position = pos
	e._ready()
	e.setup(data["enemies"][String(kind)])
	world.infected.append(e)
	nodes.append(e)
	return e


func _teardown() -> void:
	for n in nodes:
		if is_instance_valid(n):
			n.free()
	nodes.clear()


func test_contact_player_acts_first() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(80, 0))
	tc.start(&"contact", [e])
	assert_eq(tc.whose, &"player")
	assert_eq(tc.round_num, 1)
	var a := tc.available_actions()
	for x in [&"shoot", &"aim", &"retreat", &"flashlight", &"flee"]:
		assert_true(a.has(x), "falta %s" % x)
	assert_false(a.has(&"push"), "ninguém a Perto")
	assert_false(a.has(&"talk"), "sem estágio 1")
	assert_false(a.has(&"quiet"), "jogador com luz")
	assert_false(a.has(&"reload"), "tambor cheio")
	assert_true(player.in_turn and e.in_turn, "mundo travado")
	_teardown()


func test_ambush_enemies_act_first_and_grab() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(60, 0))
	tc.start(&"ambush", [e])
	assert_eq(tc.whose, &"player", "depois da emboscada, vez do jogador")
	assert_eq(tc.round_num, 1)
	assert_eq(player.hp, 85, "comum chegou a Perto e agarrou (15)")
	assert_eq(player.grabbed_by, e)
	assert_true(e.global_position.x <= 40.0)
	_teardown()


func test_surprise_first_shot_counts_as_aimed() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(80, 0))
	tc.start(&"surprise", [e])
	assert_true(player.aimed)
	assert_eq(tc.hit_chance_for(e), 85, "Médio 65 + Mirar 20")
	assert_eq(tc.hit_tier_for(e), &"firm")
	_teardown()


func test_shoot_spends_ammo_makes_noise_and_damage() -> void:
	_setup(7)
	var e := _enemy(&"common", Vector2(80, 0))
	tc.start(&"contact", [e])
	var info := tc.do_action(&"shoot", e)
	assert_true(info.ok)
	assert_eq(player.mag, 5)
	assert_eq(world.noises[0].radius, 200.0, "tiro: onda de 200 px")
	if info.hit:
		assert_eq(info.damage, 10)
	assert_eq(e.hp, 20 if info.hit else 30)
	assert_eq(tc.round_num, 2, "infectado agiu e veio a rodada 2")
	_teardown()


func test_dry_click_spends_round() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(150, 0))
	tc.start(&"contact", [e])
	player.mag = 0
	var info := tc.do_action(&"shoot", e)
	assert_true(info.get("dry", false))
	assert_eq(e.hp, 30)
	assert_eq(tc.round_num, 2)
	_teardown()


func test_downed_disappears_and_encounter_clears() -> void:
	_setup(3)
	var e := _enemy(&"common", Vector2(20, 0))
	tc.start(&"contact", [e])
	for i in 12:
		if not tc.active:
			break
		if player.mag == 0:
			player.mag = 6
		if tc.whose == &"player":
			tc.do_action(&"shoot" if tc.available_actions().has(&"shoot") else &"push", e)
	assert_false(tc.active)
	assert_eq(ended, [&"cleared"])
	assert_true(e.is_queued_for_deletion(), "derrubado some (decisão 14)")
	assert_false(e.is_in_group(&"infected"))
	assert_false(player.in_turn)
	_teardown()


func test_push_only_near_pushes_stuns_and_frees_grab() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(60, 0))
	tc.start(&"ambush", [e])
	assert_eq(player.grabbed_by, e)
	assert_true(tc.available_actions().has(&"push"))
	var x0 := e.global_position.x
	tc.do_action(&"push", e)
	assert_eq(player.grabbed_by, null)
	assert_eq(player.stamina, 3.0, "1 fôlego")
	assert_eq(world.noises[0].radius, 40.0)
	# Atordoado: não age na rodada; continua longe.
	assert_true(is_equal_approx(e.global_position.x, x0 + 56.0), "afastou 56 px e ficou parado")
	assert_eq(player.hp, 85)
	_teardown()


func test_grab_penalty_for_other_actions() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(60, 0))
	tc.start(&"ambush", [e])
	tc.do_action(&"aim")
	# -10 da penalidade e -15 do ataque seguinte (ainda a Perto).
	assert_eq(player.hp, 85 - 10 - 15)
	_teardown()


func test_flee_needs_nobody_near_and_ends() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(60, 0))
	tc.start(&"ambush", [e])
	assert_false(tc.available_actions().has(&"flee"), "alguém a Perto")
	_teardown()
	_setup()
	var f := _enemy(&"common", Vector2(150, 0))
	tc.start(&"contact", [f])
	var info := tc.do_action(&"flee")
	assert_true(info.ok)
	assert_eq(player.stamina, 0.0, "todo o fôlego")
	assert_eq(ended.back(), &"fled")
	assert_false(f.is_chasing(), "quem estava na luta perde o rastro (A2)")
	assert_true(f.lost_track and f.is_blind(), "carência: não percebe o jogador por um tempo")
	assert_false(f.in_turn)
	f._physics_process(float(data["encounter"]["flee_grace_s"]) + 0.1)
	assert_false(f.is_blind(), "a carência acaba")
	_teardown()


func test_quiet_only_in_dark_and_loses_track() -> void:
	_setup(5)
	world.lit = false
	player.flashlight_on = false
	var e := _enemy(&"common", Vector2(180, 0))
	tc.start(&"contact", [e])
	assert_true(tc.available_actions().has(&"quiet"))
	var info := tc.do_action(&"quiet")
	if info.lost.has(e):
		assert_false(tc.is_participant(e))
		assert_true(e.lost_track)
		assert_eq(ended.back(), &"lost")
	else:
		assert_true(tc.is_participant(e))
	world.lit = true
	_teardown()


func test_retreat_out_of_range_ends_encounter() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(190, 0))
	tc.start(&"contact", [e])
	tc.do_action(&"retreat", null, Vector2(-500, 0))
	assert_eq(player.global_position, Vector2(-48, 0), "recua no máximo 48 px")
	assert_false(tc.active)
	assert_eq(ended, [&"lost"])
	_teardown()


func test_runner_screams_then_runs() -> void:
	_setup()
	var r := _enemy(&"runner", Vector2(190, 0))
	tc.start(&"contact", [r])
	tc.do_action(&"aim")
	assert_eq(r.last_action, &"scream")
	assert_eq(world.noises.back().source, r)
	tc.do_action(&"flashlight")
	assert_true(r.global_position.x < 100.0, "corre 110 px")
	_teardown()


func test_reinforcement_joins_when_crossing_200() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(100, 0))
	var far := _enemy(&"common", Vector2(260, 0))
	tc.start(&"contact", [e])
	tc.do_action(&"shoot", e)  # barulho de 200 px: o de 260 px não ouve
	assert_false(far.is_alert())
	far.hear(Vector2.ZERO, 300.0, null)  # barulho maior (ex.: outro tiro)
	tc.do_action(&"aim")
	assert_true(tc.is_participant(far) or far.global_position.x < 260.0, "anda no passo dele")
	for i in 2:
		if tc.active and tc.whose == &"player":
			tc.do_action(&"aim" if tc.available_actions().has(&"aim") else &"flashlight")
	assert_true(tc.is_participant(far) or not tc.active, "entrou ao cruzar 200 px")
	_teardown()


func test_stamina_regen_reload_and_heal() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(190, 0))
	tc.start(&"contact", [e])
	player.stamina = 2.0
	player.mag = 2
	player.reserve = 10
	tc.do_action(&"reload")
	assert_eq(player.mag, 5)
	assert_eq(player.reserve, 7)
	assert_eq(player.stamina, 3.0, "recupera 1 por rodada sem gastar")
	player.hp = 50
	tc.do_action(&"item")
	assert_eq(player.hp, 85, "curativo +35")
	assert_eq(player.bandages, 2)
	_teardown()


func test_hit_tier_dark_far_is_hard() -> void:
	_setup()
	world.lit = false
	var e := _enemy(&"common", Vector2(180, 0))
	tc.start(&"contact", [e])
	assert_eq(tc.hit_chance_for(e), 15, "Longe 40 − escuro 25")
	assert_eq(tc.hit_tier_for(e), &"hard")
	world.lit = true
	_teardown()


func test_actions_unavailable_outside_player_turn() -> void:
	_setup()
	assert_true(tc.available_actions().is_empty(), "sem encontro")
	var info := tc.do_action(&"shoot")
	assert_false(info.ok)
	_teardown()


# --- T-011: intenção, item e mira externa ---

func test_intent_planned_once_per_round_and_used_to_act() -> void:
	_setup(7)
	var e := _enemy(&"common", Vector2(80, 0))
	var acted: Array = []
	tc.action_resolved.connect(func(i): if i.actor is Node: acted.append(i.action))
	tc.start(&"contact", [e])
	var shown := tc.intent_for(e)
	assert_eq(shown.get("action"), &"advance")
	var state := tc.rng.state
	assert_eq(tc.intent_for(e), shown, "mesma intenção a cada consulta")
	assert_eq(tc.rng.state, state, "consultar não gasta sorteio")
	tc.do_action(&"aim")
	assert_eq(acted, [&"advance"], "age como mostrou")
	_teardown()


func test_random_intent_shown_equals_done() -> void:
	# Colapsado sorteia o passo: o mostrado tem de ser o feito em várias rodadas.
	for s in range(1, 9):
		_setup(s)
		var e := _enemy(&"common", Vector2(150, 0))
		e.stats = data["enemies"]["common"].duplicate()
		e.stats.pattern = "collapsed"
		e.stats.step_options = [0, 40, 90]
		e.hp = 999
		var acted: Array = []
		tc.action_resolved.connect(func(i): if i.actor is Node: acted.append(i.action))
		tc.start(&"contact", [e])
		player.hp = 10000
		player.max_hp = 10000
		for r in 3:
			if not tc.active:
				break
			var shown: StringName = tc.intent_for(e).get("action", &"")
			acted.clear()
			tc.do_action(&"aim" if not player.aimed else &"flashlight")
			assert_eq(acted, [shown], "semente %d rodada %d" % [s, r])
		_teardown()


func test_intent_redone_when_player_changes_situation() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(30, 0))
	tc.start(&"contact", [e])
	assert_eq(tc.intent_for(e).get("action"), &"grab", "a Perto agarra")
	var acted: Array = []
	tc.action_resolved.connect(func(i): if i.actor is Node: acted.append(i.action))
	player.stamina = 4.0
	tc.do_action(&"push", e)
	assert_eq(acted, [&"idle"], "empurrado e atordoado: não agarra")
	_teardown()


func test_intent_empty_outside_encounter() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(80, 0))
	assert_true(tc.intent_for(e).is_empty())
	tc.start(&"contact", [e])
	player.stamina = 4.0
	tc.do_action(&"flee")
	assert_true(tc.intent_for(e).is_empty(), "acabou: sem plano")
	_teardown()


func test_item_by_id_and_default_bandage_first() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(190, 0))
	tc.start(&"contact", [e])
	player.hp = 10
	assert_eq(tc.available_items(), [&"bandage", &"medkit"] as Array[StringName])
	var b0 := player.bandages
	var info := tc.do_action(&"item")
	assert_eq(info.item, &"bandage", "padrão: curativo antes de kit")
	assert_eq(player.bandages, b0 - 1)
	assert_eq(player.hp, 45)
	player.hp = 10
	info = tc.do_action(&"item", null, Vector2.ZERO, &"medkit")
	assert_eq(info.item, &"medkit", "escolhido por id")
	assert_eq(player.medkits, 0)
	assert_eq(player.hp, 85)
	info = tc.do_action(&"item", null, Vector2.ZERO, &"medkit")
	assert_false(info.ok, "sem kit: indisponível")
	assert_eq(info.reason, &"unavailable")
	_teardown()


func test_item_unknown_or_full_hp_unavailable() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(190, 0))
	tc.start(&"contact", [e])
	assert_true(tc.available_items().is_empty(), "vida cheia")
	player.hp = 50
	var info := tc.do_action(&"item", null, Vector2.ZERO, &"flare")
	assert_false(info.ok, "sinalizador ainda não existe")
	assert_eq(player.hp, 50)
	_teardown()


func test_player_external_aim_overrides_mouse() -> void:
	_setup()
	player.position = Vector2(10, 10)
	player.aim_external(Vector2(10, 50))
	assert_true(player.external_aim)
	assert_true(is_equal_approx(player.aim_angle, PI / 2.0), "mira no ponto")
	assert_eq(player._aim_point(), Vector2(10, 50))
	player.aim_external_dir(Vector2(-3, 0))
	assert_true(is_equal_approx(absf(player.aim_angle), PI), "mira na direção")
	player.position = Vector2(100, 100)
	assert_eq(player._aim_point(), Vector2(99, 100), "direção vale mesmo andando")
	player.release_external_aim()
	assert_false(player.external_aim)
	_teardown()


## Distância mínima entre pares de infectados.
func _min_gap(list: Array) -> float:
	var best := INF
	for i in list.size():
		for j in range(i + 1, list.size()):
			best = minf(best, list[i].position.distance_to(list[j].position))
	return best


func test_infected_take_distinct_spots_around_player() -> void:
	_setup()
	var gap := float(data["encounter"]["spacing_px"])
	var list := [_enemy(&"common", Vector2(70, 0)), _enemy(&"common", Vector2(74, 2)), _enemy(&"common", Vector2(78, -2))]
	tc.start(&"contact", list)
	for i in 2:
		tc.do_action(&"aim" if not player.aimed else &"flashlight")
	assert_true(_min_gap(list) >= gap - 0.01, "espaçados: %.1f px" % _min_gap(list))
	for e in list:
		assert_true(e.position.length() >= CombatRules.CONTACT_PX - 1.0, "não em cima do jogador")
		assert_true(e.position.length() <= CombatRules.NEAR_PX, "todos chegam a Perto")
	_teardown()


## Mundo com uma parede: não se chega a pontos com x < 40 e |y| < 12.
class WallWorld extends FakeWorld:
	func move_actor(a: Node2D, to: Vector2) -> Vector2:
		return a.global_position if to.x < 40.0 and absf(to.y) < 12.0 else to


func test_blocked_infected_finds_another_spot() -> void:
	world = WallWorld.new()
	_setup()
	var e := _enemy(&"common", Vector2(60, 0))
	tc.start(&"contact", [e])
	tc.do_action(&"aim")
	assert_true(e.position.distance_to(Vector2(60, 0)) > 1.0, "saiu do lugar por outra vaga")
	assert_true(e.position.length() <= CombatRules.NEAR_PX, "chegou a Perto")
	assert_false(e.position.x < 40.0 and absf(e.position.y) < 12.0, "não atravessou a parede")
	_teardown()
	world = FakeWorld.new()


func test_player_falls_on_death() -> void:
	_setup()
	player.hp = 0
	player._process(0.016)
	assert_true(player.fallen)
	assert_true(absf(player.sprite.rotation) > 1.0, "tombado")
	_teardown()
