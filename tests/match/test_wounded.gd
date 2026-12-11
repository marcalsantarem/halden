extends "res://tests/test_case.gd"
## Homem ferido (T-085, decisão 50): mapa de teste próprio (tests/match/mapa_ferido.json) com
## "inimigos"; sentado → ver → conversa → levanta e ataca (emboscada, sem acalmar); vitória,
## fuga e derrota (CONTINUAR volta sentado); estado por mapa; comum sem mudança.

const MAP := "res://tests/match/mapa_ferido.json"
const TEST_SAVE := "user://test_t085.save"


class Room extends "res://src/match/test_room.gd":
	var infected: Array = []
	var cps: Array = []
	var said: Array = []
	var reading := false
	var foes: CampaignEnemies
	var wall := false  # true: ninguém sai do lugar (contra a parede)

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

	func move_actor(a: Node2D, to: Vector2) -> Vector2:
		return a.global_position if wall else to

	func set_frozen(f: bool) -> void:
		for e in infected_list():
			e.in_turn = f

	func show_line(key: String) -> void:
		said.append(key)

	func is_reading() -> bool:
		return reading

	func world_state() -> Dictionary:
		return {"inimigos": foes.state()}

	func apply_world_state(s: Dictionary) -> void:
		foes.apply_state(s.get("inimigos", {}))


var data := CombatData.load_default()
var room: Room
var nodes: Array = []


func _setup() -> void:
	room = Room.new()
	room.hud = null
	room.data = data
	var p := Player.new()
	p._ready()
	p.setup(data)
	p.equip(&"crowbar")
	p.room = room
	room.player = p
	var tc := TurnController.new()
	tc.animate = false
	tc.rng.seed = 85
	tc.setup(room, p, data)
	room.turn = tc
	var f := CampaignEnemies.new()
	f.bind(room)
	room.foes = f
	nodes.append_array([room, p, tc, f])


## Ferido do mapa de teste, montado como a sala faria (fora da árvore).
func _wounded() -> Infected:
	var holder := Node2D.new()
	nodes.append(holder)
	var made := room.foes.spawn(CampaignEnemies.read_list(MAP), holder)
	var e: Infected = made[0]
	e._ready()
	e.room = room
	e.setup(Infected.stats_for(data["enemies"], e.kind))
	room.infected.append(e)
	return e


func _teardown() -> void:
	for n in nodes:
		if is_instance_valid(n):
			n.free()
	nodes.clear()


func _run(fn: Callable) -> void:
	_setup()
	fn.call()
	_teardown()


## Chega perto e passa pela conversa até a luta.
func _to_fight(e: Infected) -> void:
	room.player.position = e.position + Vector2(0, 40)
	room.foes.tick(0.1)
	room.player.position = e.position + Vector2(0, 16)
	for i in 6:
		room.foes.tick(5.0)


func _fight_until_over(max_rounds := 40) -> void:
	for i in max_rounds:
		if not room.turn.active:
			return
		if room.turn.available_actions().has(&"shoot"):
			room.turn.do_action(&"shoot", room.turn.participants[0])
		else:
			room.turn.do_action(&"retreat", null, room.player.position)  # espera ele chegar


func test_map_contract_and_spawn() -> void:
	var m := WorldMap.load_file(MAP)
	assert_true(m.errors.is_empty(), "mapa de teste sem erros: %s" % [m.errors])
	var list := CampaignEnemies.read_list(MAP)
	assert_eq(list.size(), 1)
	assert_eq(list[0]["tipo"], "ferido")
	assert_eq(CampaignEnemies.read_list("res://nao_existe.json"), [])
	_run(func():
		var e := _wounded()
		assert_eq(String(e.name), "ferido")
		assert_eq(e.kind, &"ferido")
		assert_eq(e.position, Vector2(6.5, 2.5) * 16.0)
		assert_eq(e.dir8, 2, "dir s")
		assert_eq(e.hp, 20, "vida do estágio 1")
		assert_false(bool(e.stats.get("calmable", true)), "sem acalmar")
		assert_eq(int(e.get_meta(&"agitation")), 3)
		assert_eq(e.state, Infected.State.SEATED)
		assert_false(e.awake)
		assert_true(e.can_interact() and e.is_in_group(&"interactable"), "USAR fala com ele")
		for tag in ["idle", "fala", "levantar", "walk", "attack", "death"]:
			assert_true(SpriteSheet.has_anim(e.sprite, tag), "folha do ferido: " + tag)
		# Sentado não ouve nem anda.
		e.hear(room.player.position, 400.0, room.player)
		assert_eq(e.state, Infected.State.SEATED, "barulho não acorda"))


func test_encounter_talk_rise_and_ambush() -> void:
	_run(func():
		var e := _wounded()
		room.player.position = e.position + Vector2(0, 80)
		room.foes.tick(0.1)
		assert_eq(room.said, [], "longe: nada")
		room.player.position = e.position + Vector2(0, 40)
		room.foes.tick(0.1)
		assert_eq(room.said, ["ferido_ver"], "a ~3 células")
		room.foes.tick(0.1)
		assert_eq(room.said.size(), 1, "fala uma vez")
		room.player.position = e.position + Vector2(0, 16)
		room.reading = true
		room.foes.tick(0.1)
		assert_eq(room.said.size(), 1, "lendo: espera")
		room.reading = false
		room.foes.tick(0.1)
		assert_eq(room.said[-1], "ferido_1")
		assert_eq(e.state, Infected.State.TALK)
		room.foes.tick(0.1)
		assert_eq(room.said[-1], "ferido_2")
		room.foes.tick(0.1)
		assert_eq(room.said[-1], "ferido_ataque")
		assert_true(e.awake and e.state == Infected.State.RISE, "levanta")
		assert_false(e.can_interact())
		assert_false(room.turn.active, "espera a animação de levantar")
		room.foes.tick(5.0)
		room.foes.tick(0.1)
		assert_true(room.turn.active, "combate por turnos")
		assert_eq(room.turn.kind, &"ambush", "ele ataca primeiro")
		assert_eq(room.player.hp, 90, "1º golpe: dano 10")
		assert_eq(room.turn.whose, &"player")
		var acts := room.turn.available_actions()
		assert_false(acts.has(&"talk"), "sem opção de acalmar")
		assert_true(acts.has(&"push") and acts.has(&"shoot"), "empurrar e pé de cabra")
		room.turn.mode = TurnController.MODE_SIMPLE
		room.turn._auto_talk()
		assert_eq(int(e.get_meta(&"agitation")), 3, "falar automático não acalma"))


func test_interact_starts_talk() -> void:
	_run(func():
		var e := _wounded()
		e.interact(room.player)
		assert_eq(room.said, ["ferido_1"], "USAR começa a conversa")
		assert_eq(e.state, Infected.State.TALK)
		assert_false(room.foes.start_talk(e), "uma conversa por vez"))


func test_victory() -> void:
	_run(func():
		var e := _wounded()
		_to_fight(e)
		assert_true(room.turn.active)
		room.player.hp = 999
		_fight_until_over()
		assert_false(room.turn.active)
		assert_true(e.hp <= 0, "derrubado")
		assert_eq(room.said[-1], "luta_vitoria")
		assert_eq(room.foes.state(), {"ferido": "morto"}, "fica no save do mapa")
		# Mapa de novo com o estado salvo: não volta.
		var again := _wounded()
		room.foes.apply_state({"ferido": "morto"})
		assert_true(again.hp <= 0, "morto continua morto"))


func test_flee() -> void:
	_run(func():
		var e := _wounded()
		_to_fight(e)
		assert_true(room.turn.active)
		# Empurrado para longe; ninguém a Perto: dá para fugir.
		e.position = room.player.position + Vector2(0, -60)
		assert_true(room.turn.available_actions().has(&"flee"))
		room.turn.do_action(&"flee")
		assert_false(room.turn.active)
		assert_eq(room.foes.state(), {"ferido": "fuga"}, "fuga vale na hora (J2)")
		room.player.position = e.position + Vector2(0, 30)
		room.foes.tick(0.1)
		assert_false(room.said.has("luta_fuga"), "ainda colado nele")
		# A loja é pequena: ~4 células bastam (antes exigia 200 px).
		room.player.position = e.position + Vector2(0, 64)
		room.foes.tick(0.1)
		assert_eq(room.said[-1], "luta_fuga")
		room.foes.tick(0.1)
		assert_eq(room.said.count("luta_fuga"), 1, "fala uma vez")
		# Volta ao mapa: em pé, sem a conversa.
		var again := _wounded()
		room.foes.apply_state({"ferido": "fuga"})
		assert_true(again.awake)
		assert_eq(again.state, Infected.State.WANDER)
		assert_false(again.can_interact()))


## J2: sair pela porta no meio da luta grava "fuga"; na volta, sem a conversa.
func test_door_during_fight_saves_fled() -> void:
	_run(func():
		var e := _wounded()
		_to_fight(e)
		assert_true(room.turn.active)
		var s := room.foes.state()
		assert_eq(s, {"ferido": "fuga"}, "save do mapa no meio da luta")
		room.turn.abort()
		var again := _wounded()
		room.foes.apply_state(s)
		assert_true(again.awake and not again.can_interact(), "não repete a conversa"))


## J3: recuar e fugir (ele volta ao contato, mas a fuga vale logo depois do recuo).
func test_retreat_then_flee() -> void:
	_run(func():
		var e := _wounded()
		_to_fight(e)
		room.player.hp = 999
		var t := room.turn
		assert_false(t.available_actions().has(&"flee"), "colado nele: não foge")
		assert_eq(t.unavailable_reason(&"flee"), &"someone_near")
		var away: Vector2 = room.player.position + (room.player.position - e.position).normalized() * 48.0
		t.do_action(&"retreat", null, away)
		assert_true(t.active)
		assert_eq(t.whose, &"player")
		assert_true(t.available_actions().has(&"flee"), "recuou: dá para fugir")
		t.do_action(&"flee")
		assert_false(t.active)
		assert_eq(room.foes.state(), {"ferido": "fuga"}))


## J3: recuar contra a parede (não sai do lugar) não abre a fuga; agarrado nunca foge.
func test_blocked_retreat_and_grab_keep_fight() -> void:
	_run(func():
		var e := _wounded()
		_to_fight(e)
		room.player.hp = 999
		var t := room.turn
		room.wall = true
		t.do_action(&"retreat", null, room.player.position + Vector2(0, 48))
		if t.whose == &"player" and e.stunned == 0:
			assert_false(t.available_actions().has(&"flee"), "recuo travado não abre a fuga")
		room.wall = false
		e.stunned = 1
		assert_true(t.available_actions().has(&"flee"), "atordoado a Perto não segura a fuga")
		room.player.grabbed_by = e
		assert_eq(t.unavailable_reason(&"flee"), &"grabbed")
		room.player.grabbed_by = null)


## J3: empurrar contra a parede atordoa, mas não duas rodadas seguidas: a luta não trava.
func test_push_against_wall_does_not_stunlock() -> void:
	_run(func():
		var e := _wounded()
		_to_fight(e)
		room.player.hp = 999
		room.wall = true
		var t := room.turn
		var hp0: int = room.player.hp
		var info: Dictionary = t.do_action(&"push", e)
		assert_true(info.ok)
		assert_false(info.get("resisted", false), "1º empurrão atordoa")
		assert_eq(room.player.hp, hp0, "atordoado não ataca")
		info = t.do_action(&"push", e)
		assert_true(info.ok)
		assert_true(info.get("resisted", false), "não atordoa de novo na rodada seguinte")
		assert_true(room.player.hp < hp0, "ele ataca")
		var stunned := 0
		for i in 20:
			if not t.active:
				break
			info = t.do_action(&"push", e)
			if not info.get("resisted", false):
				stunned += 1
		assert_true(stunned <= 11, "no máximo uma rodada sim, outra não")
		if not t.active:
			return
		# Empurrar e fugir, mesmo contra a parede: o empurrão que atordoa abre a fuga.
		info = t.do_action(&"push", e)
		if info.get("resisted", false):
			assert_false(t.available_actions().has(&"flee"), "empurrão sem efeito não abre a fuga")
			info = t.do_action(&"push", e)
		assert_false(info.get("resisted", false))
		assert_true(t.available_actions().has(&"flee"), "empurrou: dá para fugir")
		t.do_action(&"flee")
		assert_false(t.active))


## J4: nome do ferido no registro da luta.
func test_wounded_name_in_log() -> void:
	assert_eq(UiText.t("enemy.ferido"), "FERIDO")
	assert_eq(CombatUiLogic.enemy_message(&"ferido", &"attack", 10), "FERIDO ATACA -10")


func test_defeat_continue_from_checkpoint() -> void:
	_run(func():
		var e := _wounded()
		room.player.position = e.position + Vector2(0, 100)
		room.save_checkpoint(&"entrada_posto")
		room.player.hp = 5
		_to_fight(e)
		assert_eq(room.player.hp, 0, "morreu na emboscada")
		assert_false(room.turn.active)
		assert_true(room.continue_from_checkpoint(), "CONTINUAR")
		assert_eq(room.player.hp, 100)
		assert_eq(room.player.position, e.position + Vector2(0, 100))
		assert_false(e.awake, "ferido volta sentado")
		assert_eq(e.state, Infected.State.SEATED)
		assert_eq(e.hp, 20)
		assert_true(e.can_interact())
		assert_false(room.foes.is_talking())
		room.said.clear()
		room.player.position = e.position + Vector2(0, 40)
		room.foes.tick(0.1)
		assert_eq(room.said, ["ferido_ver"], "o encontro recomeça"))


func test_snapshot_without_infected_keeps_them() -> void:
	_run(func():
		var e := _wounded()
		var snap := SaveState.capture(room, &"x")
		snap.erase("infected")  # viagem: retrato do outro mapa
		SaveState.apply(room, snap)
		assert_true(e.hp > 0 and not e.dying, "não derruba o ferido deste mapa"))


func test_common_unchanged() -> void:
	_run(func():
		var c := Infected.new()
		c.position = Vector2(300, 300)
		c._ready()
		c.room = room
		c.setup(Infected.stats_for(data["enemies"], &"common"))
		nodes.append(c)
		assert_eq(c.stats, data["enemies"]["common"])
		assert_eq(c.sheet, SpriteSheet.INFECTED)
		assert_true(c.awake)
		assert_eq(c.state, Infected.State.WANDER)
		assert_false(c.is_in_group(&"interactable"))
		c.hear(c.position + Vector2(20, 0), 100.0, null)
		assert_eq(c.state, Infected.State.INVESTIGATE, "ouve como antes")
		assert_eq(Infected.stats_for(data["enemies"], &"incubating"), data["enemies"]["incubating"]))


func test_campaign_spawns_from_map_and_saves_state() -> void:
	CampaignWorld.pending = {}
	var main: Node = load("res://src/core/campanha.tscn").instantiate()
	var world: CampaignWorld = main.get_node("Campaign")
	world.save_path = TEST_SAVE
	world.change_scene = false
	world.prologue = false
	world.map_path = MAP
	world.kit = IsoKit.load_file()
	world.load_map()
	var p := Player.new()
	p._ready()
	p.setup(data, "start_act1")
	p.position = world.map.spawn
	world.player = p
	world.add_foes()
	var e: Infected = world.get_node("Actors/ferido")
	assert_not_null(e, "ferido nos atores")
	assert_eq(e.kind, &"ferido")
	assert_eq(e.position, Vector2(6.5, 2.5) * 16.0)
	assert_true(world.interactions.lines("ferido_1").size() > 0, "textos do posto")
	world.foes.states = {"ferido": "fuga"}
	var s := world.world_state()
	assert_eq(s["mapas"]["mapa_ferido"]["inimigos"], {"ferido": "fuga"})
	var snap := world.travel("outro", "porta")
	assert_false(snap.has("infected"), "viagem não leva os infectados deste mapa")
	SaveState.delete_file(TEST_SAVE)
	CampaignWorld.pending = {}
	p.free()
	main.free()
