extends "res://tests/test_case.gd"
## Animações iso ligadas no jogo (T-056, arte.md 4): base, ações de uma vez, morte e o turno.


class FakeWorld extends Node:
	var infected: Array = []
	var player: Node2D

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

	func infected_list() -> Array:
		return infected.filter(func(e): return is_instance_valid(e) and e.hp > 0)

	func set_frozen(f: bool) -> void:
		for e in infected_list():
			e.in_turn = f


var data := CombatData.load_default()
var nodes: Array = []


func _teardown() -> void:
	for n in nodes:
		if is_instance_valid(n):
			n.free()
	nodes.clear()


func _world() -> FakeWorld:
	var w := FakeWorld.new()
	nodes.append(w)
	return w


func _player() -> Player:
	var p := Player.new()
	p._ready()
	p.setup(data)
	nodes.append(p)
	return p


func _infected(world: FakeWorld = null, pos := Vector2(20, 0)) -> Infected:
	var e := Infected.new()
	e.position = pos
	e._ready()
	e.setup(data["enemies"]["common"])
	e.room = world
	if world:
		world.infected.append(e)
	nodes.append(e)
	return e


func _turn(world: FakeWorld, p: Player, seed := 1) -> TurnController:
	var tc := TurnController.new()
	tc.animate = false
	tc.rng.seed = seed
	world.player = p
	tc.setup(world, p, data)
	nodes.append(tc)
	return tc


## Termina a animação de uma vez (o runner não roda quadros): para no último quadro.
func _finish(s: AnimatedSprite2D) -> void:
	s.frame = s.sprite_frames.get_frame_count(s.animation) - 1
	s.pause()


func _base(s: AnimatedSprite2D) -> String:
	return SpriteSheet.base_of(s.animation)


func test_sheets_have_all_animations() -> void:
	var p := _player()
	for a in ["idle", "walk", "run", "aim", "shoot", "reload", "melee", "push", "use", "hit", "death", "crouch",
			"crouch_walk"]:
		assert_true(SpriteSheet.has_anim(p.sprite, a), "protagonista: %s" % a)
	var e := _infected()
	for a in ["idle", "walk", "alert", "attack", "grab", "hit", "stun", "death"]:
		assert_true(SpriteSheet.has_anim(e.sprite, a), "infectado: %s" % a)
	assert_true(absf(SpriteSheet.length_s(p.sprite, "shoot") - 0.2) < 0.001, "shoot: 60 + 140 ms")
	assert_true(absf(SpriteSheet.length_s(e.sprite, "attack") - 0.79) < 0.001, "attack: 790 ms")
	assert_eq(SpriteSheet.length_s(p.sprite, "nada"), 0.0)
	_teardown()


func test_player_base_run_and_aim() -> void:
	var p := _player()
	p.running = true
	p.update_animation(Player.RUN_SPEED)
	assert_eq(String(p.sprite.animation), "run_s", "correndo: run")
	assert_true(absf(p.sprite.speed_scale - 1.0) < 0.01, "run no ritmo exportado")
	p.running = false
	p.update_animation(Player.WALK_SPEED)
	assert_eq(String(p.sprite.animation), "walk_s")
	p.aimed = true
	p.update_animation(0.0)
	assert_eq(String(p.sprite.animation), "aim_s", "parado mirando a pistola: aim")
	p.equip(&"knife")
	p.update_animation(0.0)
	assert_eq(String(p.sprite.animation), "idle_s", "faca em mãos: sem pose de pistola")
	_teardown()


## T-116: agachado troca para crouch (parado) e crouch_walk (andando), nas 8 direções.
func test_player_crouch_anims() -> void:
	var p := _player()
	assert_true(p.has_crouch_anim(), "folha com crouch e crouch_walk")
	p.set_crouch(true)
	p.update_animation(0.0)
	assert_eq(String(p.sprite.animation), "crouch_s", "agachado parado: crouch")
	assert_eq(p.sprite.scale, Vector2.ONE, "sem achatar")
	p.update_animation(Player.CROUCH_SPEED)
	assert_eq(String(p.sprite.animation), "crouch_walk_s", "agachado andando: crouch_walk")
	assert_true(absf(p.sprite.speed_scale - 1.0) < 0.01, "crouch_walk no ritmo exportado")
	p.dir8 = 4
	p.update_animation(Player.CROUCH_SPEED)
	assert_eq(String(p.sprite.animation), "crouch_walk_e")
	assert_true(p.sprite.flip_h, "w = e espelhado")
	p.set_crouch(false)
	p.update_animation(Player.WALK_SPEED)
	assert_eq(String(p.sprite.animation), "walk_e", "levantou: walk")
	p.update_animation(0.0)
	assert_eq(String(p.sprite.animation), "idle_e")
	_teardown()


func test_one_shot_plays_then_back_to_base_and_follows_direction() -> void:
	var p := _player()
	assert_true(p.play_action(&"shoot") > 0.0)
	assert_eq(String(p.sprite.animation), "shoot_s")
	assert_eq(p.sprite.frame, 0)
	p.dir8 = 4  # w = e espelhado: a ação continua na nova direção
	p.update_animation(0.0)
	assert_eq(String(p.sprite.animation), "shoot_e")
	assert_true(p.sprite.flip_h)
	p.update_animation(Player.WALK_SPEED)
	assert_eq(_base(p.sprite), "shoot", "andar não corta a ação")
	_finish(p.sprite)
	p.update_animation(0.0)
	assert_eq(String(p.sprite.animation), "idle_e", "terminou: volta à base")
	assert_eq(p.action_anim, "")
	assert_eq(p.play_action(&"nada"), 0.0, "sem a tag: não toca")
	_teardown()


func test_view_direction_change_keeps_action() -> void:
	var p := _player()
	var v := IsoActorView.attach(p)
	p.play_action(&"melee")
	p.sprite.set_frame_and_progress(2, 0.0)
	v.apply_direction(6)
	assert_eq(String(p.sprite.animation), "melee_n", "vista troca a direção sem trocar a ação")
	assert_eq(p.sprite.frame, 2, "mesmo quadro")
	_teardown()


func test_player_death_holds_last_frame() -> void:
	var p := _player()
	p.hp = 0
	p._process(0.016)
	assert_true(p.fallen)
	assert_eq(String(p.sprite.animation), "death_s")
	_finish(p.sprite)
	p.update_animation(Player.WALK_SPEED)
	assert_eq(String(p.sprite.animation), "death_s", "morto: fica na death")
	assert_eq(p.sprite.frame, 3, "último quadro")
	assert_eq(p.play_action(&"hit"), 0.0, "morto não toca ação")
	_teardown()


func test_infected_alert_grab_and_death() -> void:
	var world := _world()
	var p := _player()
	world.player = p
	var e := _infected(world)
	assert_true(e.play_action(&"alert") > 0.0)
	assert_eq(String(e.sprite.animation), "alert_s")
	_finish(e.sprite)
	e.update_animation(0.0)
	assert_eq(String(e.sprite.animation), "idle_s", "alerta terminou: idle")
	p.grabbed_by = e
	e.update_animation(0.0)
	assert_eq(String(e.sprite.animation), "grab_s", "agarrando: grab")
	assert_true(e.sprite.sprite_frames.get_animation_loop(&"grab_s"), "grab repete")
	p.grabbed_by = null
	e.update_animation(Infected.WALK_ANIM_SPEED)
	assert_eq(String(e.sprite.animation), "walk_s")
	e.knock_down()  # fora da árvore: some na hora
	assert_true(e.is_queued_for_deletion())
	assert_eq(e.play_action(&"hit"), 0.0)
	_teardown()


func test_turn_actions_play_animations() -> void:
	var world := _world()
	var p := _player()
	var tc := _turn(world, p)
	var e := _infected(world, Vector2(20, 0))
	e.hp = 999
	e.max_hp = 999
	tc.start(&"contact", [e])
	var info := tc.do_action(&"push", e)
	assert_true(info.ok)
	assert_true(float(info.anim_s) > 0.0, "info.anim_s")
	# A fase dos infectados (síncrona) já rodou: o atordoado não ataca, fica na stun.
	assert_eq(_base(p.sprite), "push", "jogador empurra")
	assert_eq(_base(e.sprite), "stun", "infectado empurrado: stun")
	_teardown()


func test_shot_hit_and_enemy_attack_animations() -> void:
	var world := _world()
	var p := _player()
	var tc := _turn(world, p)
	var e := _infected(world, Vector2(20, 0))
	e.hp = 999
	e.max_hp = 999
	var shots: Array = []
	tc.action_resolved.connect(func(i): shots.append(i))
	tc.start(&"contact", [e])
	var hit_seen := false
	var attack_seen := false
	for i in 8:
		if not tc.active or tc.whose != &"player":
			break
		shots.clear()
		var hp_before := p.hp
		var info := tc.do_action(&"shoot", e)
		if info.get("hit", false):
			hit_seen = true
		for r in shots:
			if r.actor is Node and r.hit:
				attack_seen = true
				assert_eq(_base(e.sprite) in ["attack", "grab"], true, "bote: attack")
				assert_true(float(r.anim_s) > 0.0)
		if p.hp < hp_before and p.hp > 0 and shots.size() > 1:
			assert_eq(_base(p.sprite), "hit", "jogador levou dano: hit")
		else:
			assert_eq(_base(p.sprite), "shoot", "jogador atirou: shoot")
	assert_true(hit_seen and attack_seen, "houve acerto e bote no teste")
	_teardown()


func test_melee_animation() -> void:
	var world := _world()
	var p := _player()
	p.add_weapon(&"knife")
	p.equip(&"knife")
	var tc := _turn(world, p)
	var e := _infected(world, Vector2(15, 0))
	e.hp = 999
	tc.start(&"contact", [e])
	var info := tc.do_action(&"shoot", e)
	assert_true(info.get("melee", false))
	assert_true(_base(p.sprite) in ["melee", "hit"], "golpe (ou o contra-ataque por cima)")
	_teardown()


func test_enemy_phase_waits_for_short_animation() -> void:
	assert_true(TurnController.PLAYER_ANIM_MAX_S <= 0.5, "espera curta: não trava o turno")
	assert_true(TurnController.ENEMY_ANIM_MAX_S < 1.0)
