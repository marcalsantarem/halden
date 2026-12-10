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


func _setup(seed := 1, mode: StringName = TurnController.MODE_CLASSIC) -> void:
	player = Player.new()
	player._ready()  # fora da árvore: o runner não roda quadros
	player.setup(data)
	nodes.append(player)
	tc = TurnController.new()
	tc.animate = false
	tc.mode = mode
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
		assert_eq(info.damage, 15)
	assert_eq(e.hp, 15 if info.hit else 30)
	assert_eq(tc.round_num, 2, "infectado agiu e veio a rodada 2")
	_teardown()


func test_dry_click_spends_round() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(150, 0))
	tc.start(&"contact", [e])
	player.mag = 0
	player.reserve = 0
	var info := tc.do_action(&"shoot", e)
	assert_true(info.get("dry", false))
	assert_eq(e.hp, 30)
	assert_eq(tc.round_num, 2)
	_teardown()


func test_shoot_empty_with_reserve_reloads() -> void:
	for mode in [TurnController.MODE_CLASSIC, TurnController.MODE_SIMPLE]:
		_setup(1, mode)
		var e := _enemy(&"common", Vector2(150, 0))
		tc.start(&"contact", [e])
		player.mag = 0
		player.reserve = 6
		var info := tc.do_action(&"shoot", e)
		assert_true(info.ok, "atirar vazio recarrega (%s)" % mode)
		assert_eq(info.action, &"reload")
		assert_true(info.get("auto_reload", false))
		assert_false(info.get("dry", false), "sem clique seco")
		assert_eq(info.text_key, &"msg.reload")
		assert_eq(player.mag, 3)
		assert_eq(player.reserve, 3)
		assert_eq(e.hp, 30, "não atirou")
		assert_eq(tc.round_num, 2, "gastou a vez")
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
	assert_eq(player.bandages, 1)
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
	assert_eq(SpriteSheet.base_of(player.sprite.animation), "death", "queda com a animação death (T-056)")
	assert_eq(player.sprite.rotation, 0.0, "sem o tombo antigo")
	_teardown()


# --- Modo simples (T-033, combate-simplificado.md 8) ---

func test_default_mode_is_classic_and_switch_only_outside() -> void:
	var t := TurnController.new()
	assert_eq(t.mode, TurnController.MODE_CLASSIC, "decisão 26")
	t.free()
	_setup(1, TurnController.MODE_SIMPLE)
	assert_true(tc.set_mode(TurnController.MODE_CLASSIC))
	assert_false(tc.set_mode(&"bogus"))
	var e := _enemy(&"common", Vector2(80, 0))
	tc.start(&"contact", [e])
	assert_false(tc.set_mode(TurnController.MODE_SIMPLE), "na luta não troca")
	assert_eq(tc.mode, TurnController.MODE_CLASSIC)
	_teardown()


func test_simple_actions_filtered_with_reasons() -> void:
	_setup(1, TurnController.MODE_SIMPLE)
	var e := _enemy(&"common", Vector2(80, 0))
	player.hp = player.max_hp
	tc.start(&"contact", [e])
	assert_eq(tc.available_actions(), [&"shoot", &"flee"] as Array[StringName])
	assert_eq(tc.unavailable_reason(&"push"), &"nobody_near")
	assert_eq(tc.unavailable_reason(&"item"), &"full_hp")
	assert_eq(tc.unavailable_reason(&"reload"), &"full_mag")
	assert_eq(tc.unavailable_reason(&"aim"), &"not_in_mode")
	assert_eq(tc.unavailable_reason(&"retreat"), &"not_in_mode")
	assert_eq(tc.unavailable_reason(&"shoot"), &"")
	var info := tc.do_action(&"aim")
	assert_false(info.ok)
	assert_eq(info.why, &"not_in_mode")
	assert_eq(info.text_key, &"turn.unavailable")
	_teardown()


func test_simple_near_enemy_blocks_flee_and_stamina() -> void:
	_setup(1, TurnController.MODE_SIMPLE)
	var e := _enemy(&"common", Vector2(30, 0))
	tc.start(&"contact", [e])
	assert_eq(tc.unavailable_reason(&"flee"), &"someone_near")
	assert_true(tc.available_actions().has(&"push"))
	player.stamina = 0.0
	assert_eq(tc.unavailable_reason(&"push"), &"no_stamina")
	var stray := _enemy(&"common", Vector2(300, 0))
	assert_eq(tc.unavailable_reason(&"shoot", stray), &"far")
	assert_eq(tc.unavailable_reason(&"push", stray), &"no_stamina")
	_teardown()


func test_simple_reload_replaces_shoot_when_empty() -> void:
	_setup(1, TurnController.MODE_SIMPLE)
	var e := _enemy(&"common", Vector2(150, 0))
	tc.start(&"contact", [e])
	player.mag = 0
	player.reserve = 6
	var a := tc.available_actions()
	assert_true(a.has(&"reload"))
	assert_false(a.has(&"shoot"))
	assert_eq(tc.unavailable_reason(&"shoot"), &"empty")
	var info := tc.do_action(&"reload")
	assert_true(info.ok)
	assert_eq(info.text_key, &"msg.reload")
	assert_true(player.mag > 0)
	_teardown()


func test_simple_shot_not_aimed_and_info_complete() -> void:
	_setup(7, TurnController.MODE_SIMPLE)
	var e := _enemy(&"common", Vector2(80, 0))
	tc.start(&"surprise", [e])
	assert_false(player.aimed, "simples: sem Mirar")
	assert_eq(tc.hit_chance_for(e), 65, "Médio sem Mirar")
	var got: Array = []
	tc.action_resolved.connect(func(i): got.append(i))
	tc.do_action(&"shoot", e)
	assert_true(got.size() >= 1)
	for i in got:
		for k in ["target", "hit", "damage", "text_key"]:
			assert_true(i.has(k), "info sem %s (%s)" % [k, i.action])
	assert_eq(got[0].target, e)
	assert_eq(got[0].text_key, &"msg.hit" if got[0].hit else &"msg.miss")
	_teardown()


func test_simple_flashlight_points_at_target_when_shooting() -> void:
	_setup(1, TurnController.MODE_SIMPLE)
	var e := _enemy(&"common", Vector2(0, 80))
	tc.start(&"contact", [e])
	player.flashlight_on = true
	var info := tc.do_action(&"shoot", e)
	assert_true(info.get("lit", false))
	assert_true(is_equal_approx(player.aim_angle, PI / 2.0), "lanterna aponta para o alvo")
	_teardown()


func test_simple_enemies_one_at_a_time_with_order() -> void:
	_setup(1, TurnController.MODE_SIMPLE)
	var far := _enemy(&"common", Vector2(150, 0))
	var near := _enemy(&"common", Vector2(0, 90))
	var started: Array = []
	tc.actor_started.connect(func(a): started.append(a))
	tc.start(&"contact", [far, near])
	assert_eq(tc.turn_order(), [player, near, far], "jogador, depois do mais perto ao mais longe")
	assert_eq(started, [player])
	tc.do_action(&"shoot", far)
	assert_eq(started.slice(0, 3), [player, near, far])
	assert_eq(started.back(), player, "volta a vez do jogador")
	_teardown()


func test_ambush_order_enemies_first() -> void:
	_setup(1, TurnController.MODE_SIMPLE)
	var e := _enemy(&"common", Vector2(150, 0))
	var orders: Array = []
	tc.actor_started.connect(func(a): if a == e: orders.append(tc.turn_order()))
	tc.start(&"ambush", [e])
	assert_eq(orders[0], [e, player], "emboscada: infectado antes")
	_teardown()


func test_simple_auto_talk_calms_incubating() -> void:
	_setup(1, TurnController.MODE_SIMPLE)
	var calm := _enemy(&"incubating", Vector2(170, 0))
	var other := _enemy(&"common", Vector2(-150, 0))
	tc.start(&"contact", [calm, other])
	tc.do_action(&"shoot", other)
	assert_eq(int(calm.get_meta(&"agitation", 2)), 1, "não atacado nem iluminado: −1")
	_teardown()


func test_simple_shot_incubating_not_calmed() -> void:
	_setup(3, TurnController.MODE_SIMPLE)
	var e := _enemy(&"incubating", Vector2(170, 0))
	var other := _enemy(&"common", Vector2(-150, 0))
	tc.start(&"contact", [e, other])
	tc.do_action(&"shoot", e)
	assert_eq(int(e.get_meta(&"agitation", 2)), 2, "atacado: sem falar automático")
	_teardown()


func test_classic_info_complete_and_no_auto_talk() -> void:
	_setup(1)
	var calm := _enemy(&"incubating", Vector2(170, 0))
	var got: Array = []
	tc.action_resolved.connect(func(i): got.append(i))
	tc.start(&"contact", [calm])
	tc.do_action(&"flashlight")
	assert_eq(int(calm.get_meta(&"agitation", 2)), 2, "clássico: falar é ação")
	for i in got:
		for k in ["target", "hit", "damage", "text_key"]:
			assert_true(i.has(k), "info sem %s (%s)" % [k, i.action])
	assert_eq(got[0].text_key, &"msg.light_off")
	_teardown()


# --- T-022: cura ---

func test_heal_in_turn_caps_at_max_and_spends_turn() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(190, 0))
	tc.start(&"contact", [e])
	player.hp = 90
	var info := tc.do_action(&"item", null, Vector2.ZERO, &"medkit")
	assert_true(info.ok)
	assert_eq(player.hp, 100, "não passa do máximo")
	assert_eq(info.heal, 10, "info.heal = quanto subiu")
	assert_eq(player.medkits, 0)
	assert_eq(tc.round_num, 2, "gastou a vez")
	_teardown()


func test_heal_while_grabbed_takes_penalty() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(60, 0))
	tc.start(&"ambush", [e])
	assert_eq(player.grabbed_by, e)
	assert_eq(player.hp, 85)
	var info := tc.do_action(&"item")
	assert_eq(info.get("grab_penalty", 0), CombatRules.GRAB_PENALTY)
	# 85 + 35 = 100 (máximo), −10 da penalidade, −15 do agarrão seguinte.
	assert_eq(player.hp, 100 - 10 - 15)
	_teardown()


func test_heal_outside_turn() -> void:
	_setup()
	var got: Array = []
	player.healed.connect(func(it, n): got.append([it, n]))
	assert_eq(player.use_item(), 0, "vida cheia: nada")
	player.hp = 50
	assert_eq(player.use_item(), 35, "padrão: curativo")
	assert_eq(player.hp, 85)
	assert_eq(player.bandages, 1)
	assert_eq(player.use_item(&"medkit"), 15, "kit até o máximo")
	assert_eq(player.hp, 100)
	assert_eq(got, [[&"bandage", 35], [&"medkit", 15]])
	player.hp = 50
	player.in_turn = true
	assert_eq(player.use_item(), 0, "na luta: só pela ação Item")
	player.in_turn = false
	player.bandages = 0
	player.medkits = 0
	assert_eq(player.use_item(), 0, "sem item")
	assert_eq(player.hp, 50)
	_teardown()


func test_loadouts_act1_starts_empty() -> void:
	_setup()
	assert_eq([player.bandages, player.medkits], [2, 1], "sala de teste")
	player.setup(data, "start_act1")
	assert_eq([player.bandages, player.medkits, player.mag, player.reserve], [0, 0, 0, 0])
	assert_eq(player.weapons, [] as Array[StringName], "começa sem arma (decisão 28)")
	assert_eq(player.equipped, &"")
	assert_eq(data["supply_act1"]["weapons"], {"crowbar": "forest", "pistol": "station"})
	_teardown()


func test_no_weapon_only_push_item_flee() -> void:
	for mode in [TurnController.MODE_CLASSIC, TurnController.MODE_SIMPLE]:
		_setup(4, mode)
		player.weapons.clear()
		assert_true(player.equip(&""), "pode ficar sem arma")
		player.hp = 50
		player.reserve = 6
		player.mag = 0
		var e := _enemy(&"common", Vector2(30, 0))
		tc.start(&"contact", [e])
		var acts := tc.available_actions()
		assert_false(acts.has(&"shoot"), "sem arma: Atacar não (%s)" % mode)
		assert_false(acts.has(&"reload"), "sem pistola: Recarregar não (%s)" % mode)
		assert_false(acts.has(&"aim"))
		assert_eq(tc.unavailable_reason(&"shoot", e), &"no_weapon")
		assert_eq(tc.unavailable_reason(&"reload"), &"no_weapon")
		assert_true(acts.has(&"push"))
		assert_true(acts.has(&"item"))
		var info := tc.do_action(&"shoot", e)
		assert_false(info.ok)
		assert_eq(info.why, &"no_weapon")
		assert_eq(player.mag, 0, "não recarrega sozinho")
		_teardown()
	_setup()
	player.add_weapon(&"pistol")
	assert_true(player.equip(&"pistol"))
	assert_true(player.equip(&""))
	assert_eq(player.equipped, &"")
	_teardown()


# --- T-023: corpo a corpo ---

func test_equip_only_owned_weapon() -> void:
	_setup()
	assert_eq(player.equipped, &"pistol")
	assert_true(player.equip(&"knife"))
	assert_eq(player.equipped, &"knife")
	player.weapons.erase(&"crowbar")
	assert_false(player.equip(&"crowbar"), "não tem")
	assert_eq(player.equipped, &"knife")
	player.add_weapon(&"crowbar")
	assert_true(player.equip(&"crowbar"))
	_teardown()


func test_melee_only_near_no_ammo() -> void:
	_setup(2)
	var e := _enemy(&"common", Vector2(100, 0))
	tc.start(&"contact", [e])
	player.equip(&"knife")
	assert_false(tc.available_actions().has(&"shoot"), "faca: ninguém a Perto")
	assert_eq(tc.unavailable_reason(&"shoot", e), &"nobody_near")
	player.equip(&"pistol")
	assert_true(tc.available_actions().has(&"shoot"), "pistola alcança a Médio")
	player.equip(&"knife")  # troca livre: ainda é a vez do jogador
	assert_eq(tc.whose, &"player")
	e.position = Vector2(30, 0)
	assert_true(tc.available_actions().has(&"shoot"))
	var mag := player.mag
	var info := tc.do_action(&"shoot", e)
	assert_true(info.ok)
	assert_true(info.melee)
	assert_eq(info.weapon, &"knife")
	assert_eq(player.mag, mag, "sem munição")
	assert_eq(world.noises[0].radius, 20.0, "faca: barulho baixo")
	assert_eq(e.hp, 30 - 15 if info.hit else 30)
	_teardown()


func test_melee_empty_pistol_does_not_reload() -> void:
	for mode in [TurnController.MODE_CLASSIC, TurnController.MODE_SIMPLE]:
		_setup(4, mode)
		var e := _enemy(&"common", Vector2(30, 0))
		tc.start(&"contact", [e])
		player.mag = 0
		player.reserve = 6
		player.equip(&"knife")
		var info := tc.do_action(&"shoot", e)
		assert_eq(info.action, &"shoot", "faca não recarrega (%s)" % mode)
		assert_true(info.get("melee", false))
		assert_eq(player.mag, 0)
		_teardown()


func test_crowbar_damage_pushes_and_frees_grab() -> void:
	# Procura uma semente em que o golpe acerta (85% a Perto).
	for s in range(1, 20):
		_setup(s)
		var e := _enemy(&"common", Vector2(60, 0))
		tc.start(&"ambush", [e])
		assert_eq(player.grabbed_by, e)
		player.equip(&"crowbar")
		var hp0 := player.hp
		var info := tc.do_action(&"shoot", e)
		assert_true(info.ok)
		assert_eq(player.stamina, 4.0, "pé de cabra: sem fôlego (decisão 29)")
		assert_false(info.has("grab_penalty"), "atacar quem agarra não tem penalidade")
		assert_false(info.has("counter"), "pé de cabra não expõe")
		if info.hit:
			assert_eq(info.damage, 10)
			assert_eq(e.hp, 20)
			assert_true(info.get("released", false), "golpe solta o agarrão")
			assert_true(e.position.x > CombatRules.CONTACT_PX, "empurrou (80 px; voltou 40 na vez dele)")
			assert_eq(player.hp, hp0, "empurrado: não volta a agarrar nesta rodada")
			assert_eq(player.grabbed_by, null)
			_teardown()
			return
		_teardown()
	assert_true(false, "nenhum acerto em 19 sementes")


func test_knife_counter_exposes() -> void:
	# Procura sementes com e sem contra-ataque (25%) no golpe que não derruba.
	var seen_counter := false
	var seen_clean := false
	for s in range(1, 60):
		_setup(s)
		var e := _enemy(&"common", Vector2(30, 0))
		tc.start(&"contact", [e])
		player.equip(&"knife")
		var info := tc.do_action(&"shoot", e)
		assert_true(info.ok)
		if info.has("counter"):
			seen_counter = true
			assert_eq(info.counter, 15, "dano do comum")
			# Contra-ataque (15) + o agarrão da vez dele (15); sem penalidade (atacou quem agarra).
			assert_eq(player.hp, 100 - 15 - 15)
		else:
			seen_clean = true
			assert_eq(player.hp, 85, "só o agarrão da vez dele")
		assert_eq(player.grabbed_by, e)
		_teardown()
	assert_true(seen_counter, "houve contra-ataque")
	assert_true(seen_clean, "houve golpe limpo")

