extends "res://tests/test_case.gd"
## T-137 (decisões 72–75): faca de cozinha no jogo (item, arma branca, números do Ato II, golpe de
## surpresa), fim do M9 (rádio da Ferragens), saída das ruas para o centro só no Ato II, comuns
## mais lentos de dia e a fala da porta da delegacia.

const TEST_SAVE := "user://test_t137_m9.save"


## Mundo dublê do TurnController (como em test_turn_controller.gd).
class FakeWorld extends RefCounted:
	var infected: Array = []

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


## Sala dublê só com o dia (Infected.slowed_by_day).
class DayRoom extends Node:
	var day := true

	func slow_by_day() -> bool:
		return day


var act2 := CombatData.load_act2()
var world := FakeWorld.new()
var nodes: Array = []
var tc: TurnController
var player: Player


func _setup(seed: int, mode: StringName = TurnController.MODE_CLASSIC) -> void:
	world.infected.clear()
	player = Player.new()
	player._ready()
	player.setup(act2)
	nodes.append(player)
	tc = TurnController.new()
	tc.animate = false
	tc.mode = mode
	tc.rng.seed = seed
	tc.setup(world, player, act2)
	nodes.append(tc)


func _enemy(kind: StringName, pos: Vector2) -> Infected:
	var e := Infected.new()
	e.kind = kind
	e.position = pos
	e._ready()
	e.setup(Infected.stats_for(act2["enemies"], kind))
	world.infected.append(e)
	nodes.append(e)
	return e


func _teardown() -> void:
	for n in nodes:
		if is_instance_valid(n):
			n.free()
	nodes.clear()


# --- Faca: item e números ---

func test_knife_item_becomes_weapon() -> void:
	var p := Player.new()
	p._ready()
	p.setup(act2, "start_act1")
	nodes.append(p)
	assert_eq(p.equipped, &"")
	Interactions.give_item(&"faca", p)
	assert_true(p.weapons.has(&"knife"), "faca vira arma")
	assert_eq(p.equipped, &"knife", "sem arma em mãos: já equipa")
	p.weapons.erase(&"knife")
	p.add_weapon(&"crowbar")
	p.equip(&"crowbar")
	Interactions.give_item(&"faca", p)
	assert_true(p.weapons.has(&"knife"))
	assert_eq(p.equipped, &"crowbar", "não troca a arma em mãos")
	assert_true(Interactions.has_crowbar(p), "pé de cabra segue forçando portas")
	_teardown()


func test_knife_pickup_from_map_item() -> void:
	var inter := Interactions.load_file()
	CampaignWorld.add_texts(inter, CampaignWorld.TEXTS_FMT % "centro")
	var p := Player.new()
	p._ready()
	p.setup(act2, "start_act1")
	nodes.append(p)
	var it := Interactable.from_dict({"id": "faca_lareira", "celula": [1, 1], "tipo": "item", "item": "faca", "fala": "faca_achada"})
	nodes.append(it)
	var r := inter.run(it, p)
	assert_false((r.lines as Array).is_empty(), "fala faca_achada")
	assert_true(p.weapons.has(&"knife"))
	assert_true(it.used)
	_teardown()


func test_campaign_uses_act2_numbers() -> void:
	var w := CampaignWorld.new()
	w.act = 1
	assert_false(w.combat_data()["weapons"]["knife"].has("surprise_multiplier"), "Ato I sem surpresa")
	w.act = 2
	var k: Dictionary = w.combat_data()["weapons"]["knife"]
	assert_eq(int(k["damage"]), 15)
	assert_eq(int(k["noise_px"]), 20)
	assert_eq(int(k["counter_pct"]), 25)
	assert_eq(int(k["surprise_multiplier"]), 2)
	w.free()


# --- Golpe de surpresa ---

## Procura semente em que o golpe acerta (ou erra) no encontro dado.
func _strike(kind: StringName, enemy: StringName, want_hit: bool, mode := TurnController.MODE_CLASSIC,
		dist := 30.0) -> Dictionary:
	for s in range(1, 80):
		_setup(s, mode)
		var e := _enemy(enemy, Vector2(dist, 0))
		tc.start(kind, [e])
		player.equip(&"knife")
		var info := tc.do_action(&"shoot", e)
		if info.hit == want_hit:
			info["enemy"] = e
			return info
		_teardown()
	assert_true(false, "nenhuma semente")
	return {}


func test_surprise_knife_double_no_counter() -> void:
	var info := _strike(&"surprise", &"common", true)
	assert_true(info.get("surprise", false), "golpe de surpresa")
	assert_eq(info.damage, 30, "×2")
	assert_true(info.get("downed", false), "derruba o comum (30)")
	assert_false(info.has("counter"), "sem contra-ataque")
	_teardown()


func test_surprise_works_on_incubating() -> void:
	var info := _strike(&"surprise", &"incubating", true)
	assert_true(info.get("surprise", false), "vale contra a incubação (decisão 74)")
	assert_eq(info.damage, 30)
	_teardown()


func test_surprise_never_counters_over_seeds() -> void:
	# Corredor tem 20 de vida: cai; usa o comum ferido (hp alto) para ver que não há contra-ataque.
	for s in range(1, 40):
		_setup(s)
		var e := _enemy(&"common", Vector2(30, 0))
		e.hp = 100
		tc.start(&"surprise", [e])
		player.equip(&"knife")
		var info := tc.do_action(&"shoot", e)
		if info.hit:
			assert_eq(info.damage, 30)
			assert_false(info.has("counter"), "acertou de surpresa: sem contra-ataque (semente %d)" % s)
		_teardown()


func test_surprise_miss_is_normal() -> void:
	var info := _strike(&"surprise", &"common", false)
	assert_false(info.get("surprise", false), "errou: luta normal")
	assert_eq(info.damage, 0)
	_teardown()


func test_surprise_only_first_strike() -> void:
	for s in range(1, 80):
		_setup(s)
		var e := _enemy(&"common", Vector2(30, 0))
		e.hp = 200
		tc.start(&"surprise", [e])
		player.equip(&"knife")
		tc.do_action(&"shoot", e)
		if player.hp <= 0 or not tc.active or tc.whose != &"player":
			_teardown()
			continue
		var info := tc.do_action(&"shoot", e)
		if not info.hit:
			_teardown()
			continue
		assert_false(info.get("surprise", false), "2º golpe é normal")
		assert_eq(info.damage, 15)
		_teardown()
		return
	assert_true(false, "nenhuma semente com 2º golpe")


func test_no_surprise_in_contact_simple_or_crowbar() -> void:
	var c := _strike(&"contact", &"common", true)
	assert_false(c.get("surprise", false), "contato: normal")
	assert_eq(c.damage, 15)
	_teardown()
	var s := _strike(&"surprise", &"common", true, TurnController.MODE_SIMPLE)
	assert_false(s.get("surprise", false), "não vale no simplificado (decisão 74)")
	assert_eq(s.damage, 15)
	_teardown()
	for seed in range(1, 80):
		_setup(seed)
		var e := _enemy(&"common", Vector2(30, 0))
		tc.start(&"surprise", [e])
		player.equip(&"crowbar")
		var info := tc.do_action(&"shoot", e)
		if info.hit:
			assert_false(info.get("surprise", false), "pé de cabra não tem surpresa")
			assert_eq(info.damage, 10)
			_teardown()
			return
		_teardown()
	assert_true(false, "nenhum acerto com o pé de cabra")


# --- Comuns mais lentos de dia ---

func test_common_slower_by_day() -> void:
	var room := DayRoom.new()
	nodes.append(room)
	var e := Infected.new()
	e.kind = &"common"
	e.room = room
	nodes.append(e)
	var day := e.speeds()
	assert_eq(day, [10.5, 24.0, 33.0], "75% de dia")
	room.day = false
	assert_eq(e.speeds(), Infected.SPEEDS[&"common"], "noite/fim de tarde: igual")
	room.day = true
	var r := Infected.new()
	r.kind = &"runner"
	r.room = room
	nodes.append(r)
	assert_eq(r.speeds(), Infected.SPEEDS[&"runner"], "só os comuns")
	_teardown()


func test_sight_shorter_by_day() -> void:
	assert_eq(Perception.sight_reach(false, false, true), 112.5)
	assert_eq(Perception.sight_reach(false, false), Perception.SIGHT_PX)
	var o := Vector2.ZERO
	var f := Vector2.RIGHT
	assert_true(Perception.sees(o, f, Vector2(130, 0), true, false, false), "fim de tarde vê a 130")
	assert_false(Perception.sees(o, f, Vector2(130, 0), true, false, false, true), "de dia não")
	assert_true(Perception.sees(o, f, Vector2(15, 0), true, false, false, true), "colado sente igual")


# --- Campanha: saída do centro, rádio e delegacia ---

func _campaign(pending := {}) -> Node:
	CampaignWorld.pending = pending
	var main: Node = load("res://src/core/campanha.tscn").instantiate()
	var w: CampaignWorld = main.get_node("Campaign")
	w.save_path = TEST_SAVE
	w.change_scene = false
	w.kit = IsoKit.load_file()
	w.resolve_start()
	w.load_map()
	w.add_interactables()
	var p := Player.new()
	p._ready()
	p.setup(w.combat_data(), "start_act1")
	p.position = w.map.spawn
	p.room = w
	w.player = p
	w.ui = load("res://src/ui/game_ui.tscn").instantiate()
	w.set_phase(StringName(w.map.phase) if w.map.phase != "" else CampaignWorld.PHASE_NIGHT)
	return main


func _free(main: Node) -> void:
	var w: CampaignWorld = main.get_node("Campaign")
	w.player.free()
	w.ui.free()
	main.free()


func _has(w: CampaignWorld, id: String) -> bool:
	for it in w.interactable_list():
		if String(it.id) == id:
			return true
	return false


func _streets(flags: Dictionary) -> Dictionary:
	var s := {"version": SaveState.VERSION, "mapa": "ruas", "entrada": "igreja", "player": {"items": {}}}
	s.merge(flags)
	return s


func test_center_exit_only_in_act2() -> void:
	var main := _campaign(_streets({}))
	var w: CampaignWorld = main.get_node("Campaign")
	assert_eq(w.act, 1)
	assert_false(_has(w, "saida_centro"), "Ato I: não leva ao centro")
	assert_false(w.slow_by_day(), "Ato I nas ruas: fim de tarde, ritmo normal")
	_free(main)
	var main2 := _campaign(_streets({ActEnd.FLAG: true, CampaignWorld.ACT2_FLAG: true}))
	var w2: CampaignWorld = main2.get_node("Campaign")
	assert_eq(w2.act, 2)
	assert_true(_has(w2, "saida_centro"), "Ato II: saída para o centro")
	assert_true(w2.slow_by_day(), "Ato II de manhã: comuns mais lentos")
	_free(main2)


func test_center_is_day_for_infected() -> void:
	var main := _campaign({"version": SaveState.VERSION, "mapa": "centro", "entrada": "ruas", "player": {"items": {}},
			ActEnd.FLAG: true, CampaignWorld.ACT2_FLAG: true})
	var w: CampaignWorld = main.get_node("Campaign")
	assert_eq(w.map_id(), "centro")
	assert_true(w.slow_by_day())
	_free(main)


func test_radio_ends_m9() -> void:
	SaveState.delete_file(TEST_SAVE)
	var main := _campaign({"version": SaveState.VERSION, "mapa": "centro", "entrada": "ruas", "player": {"items": {}},
			ActEnd.FLAG: true, CampaignWorld.ACT2_FLAG: true})
	var w: CampaignWorld = main.get_node("Campaign")
	assert_true(w.save_game(&"teste"))
	assert_false(w.m9_done)
	var radio := Interactable.from_dict({"id": "radio_ferragens", "celula": [2, 2], "tipo": "fala", "fala": "radio_achado+radio_delegacia"})
	radio.room = w
	nodes.append(radio)
	var r := w.run_interaction(radio)
	assert_eq(r.event, CampaignWorld.EVENT_M9_END)
	assert_eq(r.lines, w.interactions.lines(CampaignWorld.M9_END_LINES))
	assert_eq(r.lines[0], w.interactions.lines("radio_achado")[0], "começa pelo rádio")
	assert_eq(r.lines[-1], w.interactions.lines("fim_centro")[-1], "termina em fim_centro")
	assert_true(w.m9_done)
	assert_eq(w.objective, CampaignWorld.OBJECTIVE_POLICE)
	var snap := SaveState.read_file(TEST_SAVE)
	assert_true(bool(snap.get(CampaignWorld.M9_FLAG, false)), "save com m9_concluido")
	assert_eq(snap.get(CampaignWorld.OBJECTIVE_KEY), "delegacia", "objetivo: delegacia")
	assert_true(bool(snap.get(CampaignWorld.ACT2_FLAG, false)), "marca do Ato II mantida")
	assert_eq(w.flow, null, "sem tela de fim")
	# De novo: só o rádio, sem refazer o fim.
	var r2 := w.run_interaction(radio)
	assert_eq(r2.event, &"")
	# Viagem leva a marca e o objetivo; a cena seguinte lê de volta.
	var t := w.travel("ruas", "centro")
	assert_true(bool(t.get(CampaignWorld.M9_FLAG, false)))
	_free(main)
	var main2 := _campaign(t)
	var w2: CampaignWorld = main2.get_node("Campaign")
	assert_true(w2.m9_done)
	assert_eq(w2.objective, CampaignWorld.OBJECTIVE_POLICE)
	assert_true(w2.has_flag(CampaignWorld.M9_FLAG))
	_free(main2)
	_teardown()
	SaveState.delete_file(TEST_SAVE)


func test_m9_texts_and_police_door_line() -> void:
	for lang in ["pt_BR", "en"]:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/i18n/centro_%s.json" % lang))
		var falas: Dictionary = parsed["falas"]
		for k in Array(CampaignWorld.M9_END_LINES.split("+")) + ["delegacia_trancada", "faca_achada"]:
			assert_true(falas.has(k) and not (falas[k] as Array).is_empty(), "%s em centro_%s" % [k, lang])
		assert_eq((falas["delegacia_trancada"] as Array).size(), 1, "curta")
