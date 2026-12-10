extends "res://tests/test_case.gd"
## T-026: arma em mãos, cura (fora e dentro da luta), aviso de checkpoint e tela de morte.


class FakeRoom extends RefCounted:
	signal checkpoint_reached(id: StringName)
	var turn: TurnController
	var player: Player
	var infected: Array = []
	var lit := true
	var restarts := 0
	var cp := false
	var continued := 0

	func restart() -> void:
		restarts += 1

	func has_checkpoint() -> bool:
		return cp

	func continue_from_checkpoint() -> bool:
		if not cp:
			return false
		continued += 1
		turn.abort()
		player.hp = player.max_hp
		return true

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
var room: FakeRoom
var ui: GameUi
var nodes: Array = []


func _setup(mode: StringName = &"simple") -> void:
	room = FakeRoom.new()
	var p := Player.new()
	p._ready()
	p.setup(data)
	room.player = p
	var tc := TurnController.new()
	tc.animate = false
	tc.mode = mode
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


# --- Funções puras ---

func test_weapon_names_and_ammo() -> void:
	assert_eq(LoadoutUi.weapon_name(&"knife"), "FACA")
	assert_eq(LoadoutUi.weapon_name(&"crowbar"), "PÉ DE CABRA")
	assert_true(LoadoutUi.shows_ammo(&"pistol"))
	assert_false(LoadoutUi.shows_ammo(&"knife"))


func test_no_weapon_hud() -> void:  # T-044: Ato I começa sem arma (decisão 28)
	assert_false(LoadoutUi.has_weapon(&""))
	assert_true(LoadoutUi.has_weapon(&"pistol"))
	assert_eq(LoadoutUi.weapon_name(&""), "SEM ARMA")
	assert_false(LoadoutUi.shows_ammo(&""), "sem contador de munição")
	assert_true(LoadoutUi.weapon_icon(&"").is_empty(), "sem ícone (não cai na faca)")
	assert_eq(LoadoutUi.weapon_icon(&"rifle"), {}, "id sem desenho: sem ícone")
	assert_eq(LoadoutUi.weapon_icon(&"knife"), LoadoutUi.ICONS[&"knife"])
	for ch in "SEM ARMA":
		assert_true(PixelFont.has_glyph(ch), "glifo %s" % ch)


func test_next_weapon_cycles() -> void:
	var w: Array[StringName] = [&"pistol", &"knife", &"crowbar"]
	assert_eq(LoadoutUi.next_weapon(w, &"pistol"), &"knife")
	assert_eq(LoadoutUi.next_weapon(w, &"crowbar"), &"pistol")
	assert_eq(LoadoutUi.next_weapon([&"knife"], &"knife"), &"", "uma arma só: não troca")


func test_melee_attack_never_reloads() -> void:
	assert_eq(SimpleCombat.button_action(&"attack", [&"reload", &"shoot"], 0, true), &"shoot")
	assert_eq(SimpleCombat.button_action(&"attack", [&"reload"], 0, true), &"", "faca sem ninguém perto: nada")
	assert_eq(SimpleCombat.button_label(&"attack", 0, true), UiText.t("act.attack"))
	assert_eq(SimpleCombat.button_action(&"attack", [&"reload", &"shoot"], 0), &"reload", "pistola segue igual")
	assert_false(SimpleCombat.pc_hint_tokens([&"shoot", &"reload"], 0, true).has(UiText.t("pc.attack_reload")))
	assert_eq(CombatUiLogic.button_label(&"shoot", true), UiText.t("act.attack"))


func test_death_options_and_rects() -> void:
	assert_eq(LoadoutUi.death_options(true), [&"continue", &"restart"] as Array[StringName])
	assert_eq(LoadoutUi.death_options(false), [&"restart"] as Array[StringName])
	var r := LoadoutUi.death_rects(Vector2(384, 216), LoadoutUi.death_options(true))
	assert_false((r[&"continue"] as Rect2).intersects(r[&"restart"]), "lado a lado")
	assert_true(Rect2(0, 0, 384, 216).encloses(r[&"restart"]))
	assert_eq(LoadoutUi.move_selection(0, -1, 2), 0)
	assert_eq(LoadoutUi.move_selection(0, 1, 2), 1)
	assert_eq(LoadoutUi.move_selection(1, 1, 2), 1)


func test_extra_buttons_dont_overlap() -> void:
	var size := Vector2(384, 216)
	var ex := LoadoutUi.explore_rects(size)
	for b in CombatUiLogic.button_rects(size, Vector4.ZERO, true).values():
		assert_false((ex[&"heal"] as Rect2).intersects(b))
		assert_false((ex[&"weapon"] as Rect2).intersects(b))
	var ws := LoadoutUi.weapon_rect_turn(size, Vector4.ZERO, true)
	for b in SimpleCombat.button_rects(size).values():
		assert_false(ws.intersects(b), "ARMA no simples")
	var wc := LoadoutUi.weapon_rect_turn(size, Vector4.ZERO, false)
	for b in CombatUiLogic.button_rects(size, Vector4.ZERO, false).values():
		assert_false(wc.intersects(b), "ARMA no clássico")
	var item: Rect2 = CombatUiLogic.button_rects(size, Vector4.ZERO, false)[&"item"]
	for c in LoadoutUi.item_choice_rects(item, [&"bandage", &"medkit"], size.x).values():
		assert_true(Rect2(Vector2.ZERO, size).encloses(c), "escolhedor dentro da tela")
		assert_false((c as Rect2).intersects(wc), "escolhedor não cobre ARMA")


func test_ui_texts_have_glyphs() -> void:
	for k in ["weapon.crowbar", "weapon.none", "death.restart", "death.continue", "hud.checkpoint", "heal.bandage", "pc.item_choice"]:
		var s := UiText.t(k)
		assert_true(s != k, "chave %s" % k)


# --- GameUi ligada ---

func test_swap_weapon_free_in_and_out_of_fight() -> void:
	_setup()
	assert_true(ui.cycle_weapon(), "fora da luta")
	assert_eq(room.player.equipped, &"knife")
	assert_true(ui.messages.visible_text().contains("FACA"), ui.messages.visible_text())
	var e := _enemy(&"common", Vector2(30, 0))
	room.turn.start(&"contact", [e])
	ui.entry_banner_t = 0.0
	var whose := room.turn.whose
	var round_n := room.turn.round_num
	assert_true(ui.cycle_weapon(), "na luta")
	assert_eq(room.turn.whose, whose, "não gasta a vez")
	assert_eq(room.turn.round_num, round_n)
	_teardown()


func test_knife_empty_gun_attack_strikes_not_reload() -> void:
	_setup()
	room.player.equip(&"knife")
	room.player.mag = 0
	room.player.reserve = 6
	var e := _enemy(&"common", Vector2(30, 0))
	room.turn.start(&"contact", [e])
	ui.entry_banner_t = 0.0
	ui.select(e)
	var hp := e.hp
	ui.act(&"attack")
	assert_eq(room.player.mag, 0, "não recarregou")
	assert_true(e.hp < hp or ui.result_t > 0.0, "golpeou")
	_teardown()


## T-028: com faca, pé de cabra ou sem arma, RECARREGAR some no clássico e no simples (R não recarrega).
func _check_no_reload(mode: StringName, weapon: StringName) -> void:
	_setup(mode)
	room.player.add_weapon(&"crowbar")
	room.player.equip(weapon)
	room.player.mag = 0
	room.player.reserve = 6
	var e := _enemy(&"common", Vector2(30, 0))
	room.turn.start(&"contact", [e])
	ui.entry_banner_t = 0.0
	var tag := "%s/%s" % [mode, weapon]
	assert_eq(room.turn.whose, &"player", tag)
	assert_false(ui.firearm(), tag)
	assert_false(ui.actions().has(&"reload"), tag)
	assert_false(CombatUiLogic.turn_buttons(ui.actions()).has(&"reload"), tag)
	assert_eq(SimpleCombat.button_action(&"attack", ui.actions(), 0, not ui.firearm()) == &"reload", false, tag)
	assert_true(SimpleCombat.button_label(&"attack", 0, not ui.firearm()) != UiText.t("act.reload_full"), tag)
	ui.act(&"reload")
	assert_eq(room.player.mag, 0, "não recarregou: " + tag)
	assert_eq(room.player.reserve, 6, tag)
	_teardown()


func test_melee_or_no_weapon_hides_reload() -> void:
	for mode in [&"classic", &"simple"]:
		for w in [&"knife", &"crowbar", &""]:
			_check_no_reload(mode, w)


func test_pistol_keeps_reload_classic() -> void:
	_setup(&"classic")
	room.player.mag = 0
	room.player.reserve = 6
	var e := _enemy(&"common", Vector2(30, 0))
	room.turn.start(&"contact", [e])
	ui.entry_banner_t = 0.0
	assert_true(ui.firearm())
	assert_true(CombatUiLogic.turn_buttons(ui.actions()).has(&"reload"))
	ui.act(&"reload")
	assert_true(room.player.mag > 0, "pistola recarrega")
	_teardown()


func test_knife_far_dims_attack() -> void:
	_setup()
	room.player.equip(&"knife")
	var e := _enemy(&"common", Vector2(150, 0))
	room.turn.start(&"contact", [e])
	ui.entry_banner_t = 0.0
	ui.select(e)
	var why := ui.simple_reason_id(&"attack")
	assert_true(why == &"nobody_near" or why == &"far", String(why))
	assert_true(ui.simple_reason(&"attack") != "")
	_teardown()


func test_heal_explore_shows_plus() -> void:
	_setup()
	room.player.hp = 50
	assert_true(ui.can_heal_explore())
	var up := ui.heal_explore()
	assert_eq(up, 35)
	assert_true(ui.messages.visible_text().contains("+35"), ui.messages.visible_text())
	assert_false(ui.popups.is_empty(), "número sobe no jogador")
	room.player.hp = room.player.max_hp
	assert_false(ui.can_heal_explore(), "vida cheia: botão some")
	_teardown()


func test_item_in_fight_opens_choice() -> void:
	for mode in [&"simple", &"classic"]:
		_setup(mode)
		room.player.hp = 40
		var e := _enemy(&"common", Vector2(150, 0))
		room.turn.start(&"contact", [e])
		ui.entry_banner_t = 0.0
		ui.act(&"item")
		assert_true(ui.item_choice_open, "curativo e kit: escolhe (%s)" % mode)
		assert_eq(room.player.medkits, 1)
		ui.pick_item(&"medkit")
		assert_false(ui.item_choice_open)
		assert_eq(room.player.medkits, 0, "usou o kit (%s)" % mode)
		assert_eq(room.player.hp, 100)
		_teardown()


func test_item_single_kind_uses_directly() -> void:
	_setup()
	room.player.hp = 40
	room.player.medkits = 0
	var e := _enemy(&"common", Vector2(150, 0))
	room.turn.start(&"contact", [e])
	ui.entry_banner_t = 0.0
	ui.act(&"item")
	assert_false(ui.item_choice_open)
	assert_eq(room.player.bandages, 1)
	_teardown()


func test_checkpoint_message() -> void:
	_setup()
	room.checkpoint_reached.emit(&"cp1")
	assert_eq(ui.messages.visible_text(), UiText.t("hud.checkpoint"))
	_teardown()


func test_death_continue_and_restart() -> void:
	_setup()
	room.player.hp = 0
	assert_eq(ui.death_options(), [&"restart"] as Array[StringName])
	room.cp = true
	assert_eq(ui.death_options().size(), 2)
	ui.move_death_selection(1)
	assert_eq(ui.death_sel, 1)
	ui.choose_death(&"continue")
	assert_eq(room.continued, 1)
	assert_false(ui.is_dead())
	assert_eq(ui.death_sel, 0)
	room.player.hp = 0
	ui.choose_death(&"restart")
	assert_eq(room.restarts, 0, "reinício adiado (call_deferred)")
	_teardown()


## H7/H8 (M3): pistola com pente; o nome da arma cabe no botão ARMA do toque.
func test_pistol_magazine_and_weapon_name_fits() -> void:
	assert_true(UiText.t("msg.reload", {n = 6}).contains("PENTE"))
	for id in [&"pistol", &"knife", &"crowbar"]:
		var s := LoadoutUi.weapon_fit_name(id, LoadoutUi.BTN_W - 4)
		assert_true(PixelFont.measure(s) <= LoadoutUi.BTN_W - 4, "cabe: " + s)


## H9 (M3): rótulo do anel fora do canto do MENU; faixa CONTATO não cobre o jogador.
func test_ring_label_and_start_banner_avoid_overlap() -> void:
	var marks: GDScript = load("res://src/ui/world_marks.gd")
	var view := Rect2(0, 0, 384, 177)
	var menu := SimpleCombat.menu_button_rect(view.size)
	assert_false(marks.ring_label_fits(view, Rect2(menu.position + Vector2(4, 2), Vector2(20, 6))), "não cai no MENU")
	assert_true(marks.ring_label_fits(view, Rect2(100, 100, 20, 6)))
	var hud: GDScript = load("res://src/ui/hud_view.gd")
	var actor: Rect2 = hud.actor_rect(Vector2(192, 88))
	var lay: Dictionary = hud.start_banner_layout(192.0, "ATAQUE SURPRESA", "PRIMEIRO TIRO", actor, 177.0)
	assert_false((lay.rect as Rect2).intersects(actor), "não cobre")
	var far: Dictionary = hud.start_banner_layout(192.0, "CONTATO", "X", hud.actor_rect(Vector2(192, 160)), 177.0)
	assert_eq(far.scale, 2, "longe: grande, no lugar")
