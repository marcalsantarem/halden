extends "res://tests/test_case.gd"
## T-099 (decisões 52 e 56): pistola do carro de polícia (item com munição curta), munição avulsa,
## inventário no save, infectados comuns do mapa ("inimigos" com "comum": posição, olhar, estado),
## combate por turnos com pistola (atirar, recarregar), agarrão do comum, morte gravada no save do
## mapa e, sem pistola, só empurrar/pé de cabra. Mapa de teste: tests/match/mapa_comum.json.

const MAP := "res://tests/match/mapa_comum.json"
const TEST_SAVE := "user://test_t099.save"


class Room extends "res://src/match/test_room.gd":
	var infected: Array = []
	var foes: CampaignEnemies
	var wall := false  # true: ninguém sai do lugar

	func infected_list() -> Array:
		return infected.filter(func(e): return is_instance_valid(e) and e.hp > 0)

	func checkpoints() -> Array:
		return []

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

	func show_line(_key: String) -> void:
		pass

	func is_reading() -> bool:
		return false

	func world_state() -> Dictionary:
		return {"inimigos": foes.state()}

	func apply_world_state(s: Dictionary) -> void:
		foes.apply_state(s.get("inimigos", {}))


var data := CombatData.load_default()
var room: Room
var holder: Node2D
var nodes: Array = []


## Jogador da campanha (start_act1: sem arma, munição nem cura).
func _setup() -> void:
	room = Room.new()
	room.hud = null
	room.data = data
	var p := Player.new()
	p._ready()
	p.setup(data, "start_act1")
	p.room = room
	room.player = p
	var tc := TurnController.new()
	tc.animate = false
	tc.rng.seed = 99
	tc.setup(room, p, data)
	room.turn = tc
	var f := CampaignEnemies.new()
	f.bind(room)
	room.foes = f
	holder = Node2D.new()
	nodes.append_array([room, p, tc, f, holder])


func _teardown() -> void:
	for n in nodes:
		if is_instance_valid(n):
			n.free()
	nodes.clear()


func _run(fn: Callable) -> void:
	_setup()
	fn.call()
	_teardown()


## Comuns do mapa de teste, montados como a sala faria (fora da árvore).
func _spawn() -> Array:
	var made := room.foes.spawn(CampaignEnemies.read_list(MAP), holder)
	for e: Infected in made:
		e._ready()
		e.room = room
		e.setup(Infected.stats_for(data["enemies"], e.kind))
		room.infected.append(e)
	return made


func _map_item(id: String) -> Interactable:
	var m := WorldMap.load_file(MAP)
	for d in m.interactions:
		if String(d.get("id", "")) == id:
			var it := Interactable.from_dict(d, m.cell)
			nodes.append(it)
			return it
	return null


func _pick_pistol() -> void:
	var it := Interactions.new()
	it.run(_map_item("carro_policia"), room.player)


func test_map_contract_and_spawn() -> void:
	var m := WorldMap.load_file(MAP)
	assert_true(m.errors.is_empty(), "mapa de teste sem erros: %s" % [m.errors])
	var list := CampaignEnemies.read_list(MAP)
	assert_eq(list.size(), 2)
	_run(func():
		var made := _spawn()
		var c1: Infected = made[0]
		var c2: Infected = made[1]
		assert_eq(String(c1.name), "comum_1")
		assert_eq(c1.kind, &"common")
		assert_eq(c1.hp, 30, "vida do comum")
		assert_true(bool(c1.stats.get("grabs", false)), "comum agarra")
		assert_eq(c1.position, Vector2(14.5, 4.5) * 16.0)
		assert_eq(c1.dir8, 3, "olha para sw")
		assert_eq(c1.state, Infected.State.WANDER, "vagando")
		assert_eq(c1.wander_radius, 32.0, "raio 2 células")
		assert_eq(c2.dir8, 4, "olha para w")
		assert_eq(c2.look, IsoMath.dir8_world(4))
		assert_eq(c2.state, Infected.State.IDLE, "parado")
		assert_false(c2.is_in_group(&"interactable"))
		# Parado desiste da perseguição e volta a ficar parado.
		c2.chase(c2.position + Vector2(-40, 0))
		c2._give_up()
		assert_eq(c2.state, Infected.State.IDLE, "volta a ficar parado")
		c1._give_up()
		assert_eq(c1.state, Infected.State.WANDER, "volta a vagar"))


func test_pick_pistol_from_police_car() -> void:
	_run(func():
		var p := room.player
		assert_false(p.weapons.has(&"pistol"))
		var obj := _map_item("carro_policia")
		var it := Interactions.new()
		it.run(obj, p)
		assert_true(p.weapons.has(&"pistol"), "pistola no inventário")
		assert_eq(p.equipped, &"pistol", "vai para a mão")
		assert_eq(p.mag, 6, "7 balas: tambor cheio")
		assert_eq(p.reserve, 1, "a 7ª na reserva")
		assert_true(obj.used)
		# De novo: o carro está vazio (sem mais balas).
		it.run(obj, p)
		assert_eq(p.mag, 6)
		assert_eq(obj.current_line(), "pistola_carro_vazio"))


func test_pistol_ammo_overflow_and_ammo_item() -> void:
	_run(func():
		var p := room.player
		p.add_weapon(&"crowbar")
		p.equip(&"crowbar")
		Interactions.give_item(&"pistola", p, 10)
		assert_eq(p.equipped, &"pistol", "a pistola vai para a mão mesmo com o pé de cabra")
		assert_eq(p.mag, 6, "tambor cheio")
		assert_eq(p.reserve, 4, "o resto na reserva")
		Interactions.give_item(&"pistola", p)
		assert_eq(p.reserve, 4 + Interactions.PISTOL_AMMO, "pistola repetida: só as balas")
		assert_eq(p.weapons.count(&"pistol"), 1)
		var it := Interactions.new()
		it.run(_map_item("balas_1"), p)
		assert_eq(p.reserve, 4 + Interactions.PISTOL_AMMO + 6, "balas avulsas na reserva")
		Interactions.give_item(&"balas", p)
		assert_eq(p.reserve, 4 + Interactions.PISTOL_AMMO + 6 + Interactions.AMMO_PICKUP))


func test_inventory_in_save() -> void:
	_run(func():
		var p := room.player
		_pick_pistol()
		p.bandages = 2
		p.mag = 3
		p.reserve = 5
		var snap := SaveState.capture(room, &"x")
		var file_snap := snap.duplicate(true)
		assert_true(SaveState.write_file(TEST_SAVE, file_snap))
		var loaded := SaveState.read_file(TEST_SAVE)
		SaveState.delete_file(TEST_SAVE)
		p.setup(data, "start_act1")  # jogo recomeça vazio
		assert_false(p.weapons.has(&"pistol"))
		SaveState.apply(room, loaded)
		assert_true(p.weapons.has(&"pistol"), "pistola volta do save")
		assert_eq(p.equipped, &"pistol")
		assert_eq(p.mag, 3)
		assert_eq(p.reserve, 5)
		assert_eq(p.bandages, 2))


func test_shoot_common_reload_and_death_saved() -> void:
	_run(func():
		var made := _spawn()
		var c1: Infected = made[0]
		var p := room.player
		_pick_pistol()
		p.reserve = 6
		p.hp = 999
		p.position = c1.position + Vector2(-60, 0)
		room.turn.start(&"contact", [c1])
		assert_true(room.turn.active)
		var shots := 0
		for i in 40:
			if not room.turn.active:
				break
			if p.mag <= 0:
				assert_true(room.turn.available_actions().has(&"reload"), "recarregar com reserva")
				room.turn.do_action(&"reload")
				assert_true(p.mag > 0, "recarregou")
				continue
			if p.grabbed_by == c1 or room.turn.available_actions().has(&"shoot"):
				room.turn.do_action(&"shoot", c1)
				shots += 1
			else:
				room.turn.do_action(&"retreat", null, p.position)
		assert_false(room.turn.active, "luta acabou")
		assert_true(c1.hp <= 0, "comum derrubado a tiro")
		assert_true(shots >= 2, "2 tiros ou mais por comum")
		assert_eq(room.foes.state(), {"comum_1": "morto"}, "morte no save do mapa")
		# Mapa montado de novo com o estado salvo: o morto não volta, o outro sim.
		room.infected.clear()
		holder = Node2D.new()
		nodes.append(holder)
		var again := _spawn()
		room.foes.apply_state({"comum_1": "morto"})
		assert_true(again[0].hp <= 0, "comum_1 continua morto")
		assert_true(again[1].hp > 0, "comum_2 vivo")
		assert_eq(again[1].state, Infected.State.IDLE, "comum_2 volta parado")
		assert_eq(room.foes.state(), {"comum_1": "morto"}))


func test_reload_in_turn() -> void:
	_run(func():
		var c1: Infected = _spawn()[0]
		var p := room.player
		_pick_pistol()
		p.mag = 1
		p.reserve = 8
		p.position = c1.position + Vector2(-150, 0)
		room.turn.start(&"contact", [c1])
		assert_true(room.turn.available_actions().has(&"reload"))
		room.turn.do_action(&"reload")
		assert_eq(p.mag, 1 + int(data["weapons"]["pistol"]["reload_per_round"]), "recarga por rodada")
		assert_eq(p.reserve, 8 - int(data["weapons"]["pistol"]["reload_per_round"])))


func test_common_grabs_and_push_frees() -> void:
	_run(func():
		var c1: Infected = _spawn()[0]
		var p := room.player
		_pick_pistol()
		p.hp = 999
		room.wall = true
		p.position = c1.position + Vector2(-14, 0)  # Perto
		room.turn.start(&"contact", [c1])
		var grabbed := false
		for i in 12:
			if not room.turn.active:
				break
			if p.grabbed_by == c1:
				grabbed = true
				break
			room.turn.do_action(&"retreat", null, p.position + Vector2(-30, 0))
		assert_true(grabbed, "comum agarra a Perto")
		assert_eq(room.turn.unavailable_reason(&"flee"), &"grabbed", "agarrado não foge")
		room.turn.do_action(&"push", c1)
		assert_true(p.grabbed_by != c1, "empurrão solta"))


func test_without_pistol_only_push_or_crowbar() -> void:
	_run(func():
		var c1: Infected = _spawn()[0]
		var p := room.player
		p.position = c1.position + Vector2(-14, 0)
		room.turn.start(&"contact", [c1])
		var acts := room.turn.available_actions()
		assert_false(acts.has(&"shoot"), "sem arma: sem atacar")
		assert_false(acts.has(&"reload"), "sem pistola: sem recarregar")
		assert_false(acts.has(&"aim"))
		assert_true(acts.has(&"push"), "empurrar")
		assert_eq(room.turn.unavailable_reason(&"reload"), &"no_weapon")
		# Com o pé de cabra: golpe a Perto, sem recarregar.
		Interactions.give_item(&"pe_de_cabra", p)
		acts = room.turn.available_actions()
		assert_true(acts.has(&"shoot"), "golpe do pé de cabra")
		assert_true(CombatRules.is_melee(room.turn.weapon()), "arma branca")
		assert_false(acts.has(&"reload"))
		room.turn.abort())


func test_campaign_spawns_commons_and_saves_death() -> void:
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
	world.add_interactables()
	world.add_foes()
	var c1: Infected = world.get_node("Actors/comum_1")
	var c2: Infected = world.get_node("Actors/comum_2")
	assert_not_null(c1, "comum nos atores")
	assert_eq(c1.kind, &"common")
	assert_eq(c2.rest_state, Infected.State.IDLE)
	var car: Interactable = world.get_node("Interactables/Interacao_carro_policia")
	assert_eq(car.item, &"pistola")
	assert_eq(car.amount, -1, "sem \"balas\": usa PISTOL_AMMO")
	c1.knock_down(false)
	var s := world.world_state()
	assert_eq(s["mapas"]["mapa_comum"]["inimigos"], {"comum_1": "morto"}, "morte por mapa")
	SaveState.delete_file(TEST_SAVE)
	CampaignWorld.pending = {}
	p.free()
	main.free()


func test_medkit_item_adds_to_player() -> void:
	_run(func():
		var p := room.player
		var before: int = p.medkits
		Interactions.give_item(&"kit", p)
		assert_eq(p.medkits, before + 1, "T-104: kit soma em medkits"))
