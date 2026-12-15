extends "res://tests/test_case.gd"
## Interface do combate simplificado (T-033): funções puras e a GameUi ligada ao TurnController real.


class FakeRoom extends RefCounted:
	var turn: TurnController
	var player: Player
	var infected: Array = []
	var lit := true
	var restarts := 0

	func restart() -> void:
		restarts += 1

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
var room := FakeRoom.new()
var ui: GameUi
var nodes: Array = []


func _setup() -> void:
	var p := Player.new()
	p._ready()
	p.setup(data)
	room.player = p
	var tc := TurnController.new()
	tc.animate = false
	tc.mode = &"simple"  # padrão é o clássico (decisão 26)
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
	room.infected.clear()


# --- Funções puras ---

func test_hp_pips_of_10() -> void:
	assert_eq(SimpleCombat.hp_pips(30, 30), Vector2i(3, 3), "comum: 3 gomos")
	assert_eq(SimpleCombat.hp_pips(20, 30), Vector2i(2, 3), "1 tiro: faltam 2")
	assert_eq(SimpleCombat.hp_pips(5, 30), Vector2i(1, 3), "gomo parcial conta")
	assert_eq(SimpleCombat.hp_pips(0, 20), Vector2i(0, 2))
	assert_eq(SimpleCombat.hp_pips(100, 100), Vector2i(10, 10), "colapsado: 10")


func test_intent_word_and_dark() -> void:
	var w := SimpleCombat.intent_word(&"advance", true)
	assert_eq(w.text, "AVANÇA")
	assert_eq(w.color, SimpleCombat.ORANGE)
	assert_eq(SimpleCombat.intent_word(&"grab", true).color, SimpleCombat.RED)
	assert_eq(SimpleCombat.intent_word(&"sit", true).text, "CALMA")
	assert_eq(SimpleCombat.intent_word(&"attack", false).text, "?", "escuro: ?")


func test_attack_becomes_reload_when_empty() -> void:
	assert_eq(SimpleCombat.button_action(&"attack", [&"shoot", &"reload"], 3), &"shoot")
	assert_eq(SimpleCombat.button_action(&"attack", [&"reload", &"push"], 0), &"reload")
	assert_eq(SimpleCombat.button_label(&"attack", 0), UiText.t("act.reload_full"))
	assert_eq(SimpleCombat.button_label(&"attack", 6), "ATACAR")


func test_simple_buttons_inside_and_apart() -> void:
	for size in [Vector2(320, 216), Vector2(468, 216)]:
		for safe in [Vector4.ZERO, Vector4(12, 0, 12, 6)]:
			var rects := SimpleCombat.button_rects(size, safe)
			assert_eq(rects.size(), 4, "só 4 ações")
			var area := Rect2(Vector2(safe.x, safe.y), size - Vector2(safe.x + safe.z, safe.y + safe.w))
			var ids := rects.keys()
			for i in ids.size():
				var r: Rect2 = rects[ids[i]]
				assert_true(area.encloses(r), "%s dentro" % ids[i])
				assert_true(r.size.y >= 24.0, "botão grande")
				for j in range(i + 1, ids.size()):
					assert_false(r.intersects(rects[ids[j]]), "%s x %s" % [ids[i], ids[j]])
			assert_true(rects[&"item"].position.x < size.x / 2.0, "Item à esquerda")
			assert_true(rects[&"attack"].size.x > rects[&"push"].size.x, "ATACAR grande")
			assert_true(rects[&"attack"].position.x > rects[&"flee"].position.x, "ATACAR na ponta direita")
			assert_false(SimpleCombat.menu_button_rect(size, safe).intersects(rects[&"attack"]))


func test_reason_texts_fit_buttons() -> void:
	for id in [&"wait", &"not_in_mode", &"no_target", &"far", &"empty", &"full_mag", &"no_ammo",
			&"nobody_near", &"someone_near", &"no_item", &"full_hp"]:
		var s := SimpleCombat.reason_text(id)
		assert_false(s.begins_with("reason."), "texto do motivo: %s" % id)
		assert_true(PixelFont.measure(s) <= SimpleCombat.BTN_W - 2, "cabe no botão: " + s)
	assert_eq(SimpleCombat.reason_text(&""), "")


func test_banners_and_mode_texts() -> void:
	assert_eq(SimpleCombat.entry_banner(&"contact").text, "COMBATE!")
	assert_eq(SimpleCombat.entry_banner(&"ambush").text, "EMBOSCADA!")
	assert_eq(SimpleCombat.entry_banner(&"ambush").color, SimpleCombat.RED)
	assert_eq(SimpleCombat.exit_banner(&"fled").text, "ESCAPOU")
	assert_eq(SimpleCombat.exit_banner(&"cleared").text, "SILÊNCIO")
	assert_eq(SimpleCombat.exit_banner(&"lost").text, "PERDEU O RASTRO")
	assert_true(SimpleCombat.exit_banner(&"dead").is_empty())
	assert_eq(UiText.t("menu.button"), "MENU")
	assert_true(PixelFont.measure(UiText.t("menu.button")) <= SimpleCombat.MENU_BTN.x - 4, "cabe no botão")


func test_popups_and_result_line() -> void:
	var hit := {actor = &"player", action = &"shoot", ok = true, hit = true, damage = 10, band = 1}
	assert_eq(SimpleCombat.popup_for(hit).text, "-10")
	assert_eq(SimpleCombat.popup_for(hit).color, SimpleCombat.WHITE)
	hit.band = CombatRules.BAND_NEAR
	assert_eq(SimpleCombat.popup_for(hit).color, SimpleCombat.YELLOW, "queima-roupa amarelo")
	assert_eq(SimpleCombat.popup_for({actor = &"player", action = &"shoot", ok = true, hit = false}).text, "ERROU")
	var bite := SimpleCombat.popup_for({action = &"attack", damage = 15})
	assert_true(bite.on_player)
	assert_eq(bite.color, SimpleCombat.RED)
	assert_eq(SimpleCombat.result_line(hit, 2).text, "ACERTOU. FALTAM 2.")
	assert_eq(SimpleCombat.result_line({action = &"grab", damage = 15}).text, "ELE TE AGARROU!")
	assert_eq(SimpleCombat.result_line({actor = &"player", action = &"item", ok = true, item = &"bandage", heal = 35}).text, "CURATIVO: +35.")


func test_auto_reload_result_line() -> void:
	var info := {actor = &"player", action = &"reload", ok = true, loaded = 6, auto_reload = true}
	assert_eq(SimpleCombat.result_line(info).text, UiText.t("msg.auto_reload"))
	assert_eq(UiText.t("msg.auto_reload"), "RECARREGANDO")
	info.erase("auto_reload")
	assert_eq(SimpleCombat.result_line(info).text, UiText.t("msg.reload", {n = 6}), "recarga manual segue igual")


# --- Com a partida ---

func test_starts_simple_with_banner_and_queue() -> void:
	_setup()
	assert_true(ui.is_simple(), "começa no simples")
	var far := _enemy(&"common", Vector2(150, 0))
	var near := _enemy(&"common", Vector2(80, 0))
	room.turn.start(&"contact", [far, near])
	assert_true(ui.entry_banner_t > 0.0, "COMBATE!")
	assert_true(ui.input_locked(), "banner: nada responde")
	var order := ui.turn_order()
	assert_true(order[0] is Player, "contato: jogador primeiro")
	assert_eq(order.size(), 3)
	assert_eq(ui.acting_now(), room.player)
	ui.tick_simple(1.1)
	assert_false(ui.input_locked())
	_teardown()


## T-041/T-047: o botão MENU (canto) funciona fora e dentro da luta; não reinicia.
## T-111: abre a PAUSA; o menu inicial só com MENU INICIAL + SIM.
func test_menu_button_in_and_out_of_fight() -> void:
	_setup()
	var r := SimpleCombat.menu_button_rect(Vector2(384, 216), ui.safe)
	assert_false(ui.press_menu_button(Vector2(5, 200)), "fora do botão")
	assert_false(ui.menu_requested)
	assert_true(ui.press_menu_button(r.get_center()), "fora da luta")
	assert_true(ui.pause.is_open(), "abre a pausa")
	assert_false(ui.menu_requested, "ainda não sai")
	ui.pause.choose(&"menu")
	ui.pause.answer(true)
	assert_true(ui.menu_requested, "pede o menu")
	ui.menu_requested = false
	var e := _enemy(&"common", Vector2(80, 0))
	room.turn.start(&"contact", [e])
	assert_true(ui.press_menu_button(r.get_center()), "na luta (mesmo no banner)")
	assert_true(ui.pause.is_open())
	ui.resume()
	assert_eq(room.restarts, 0, "não reinicia a sala")
	assert_true(ui.is_simple(), "o modo não troca pelo botão")
	room.turn.abort()
	_teardown()


func test_dim_buttons_show_reason() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(80, 0))
	room.turn.start(&"contact", [e])
	assert_eq(ui.simple_reason(&"attack"), "", "atacar aceso")
	assert_eq(ui.simple_reason(&"push"), UiText.t("reason.nobody_near"))
	assert_eq(ui.simple_reason(&"item"), UiText.t("reason.full_hp"))
	var round_before := room.turn.round_num
	ui.act(&"push")
	assert_eq(room.turn.round_num, round_before, "apagado não gasta a vez")
	assert_true(String(ui.result.text).contains(UiText.t("reason.nobody_near")), "mostra o motivo")
	_teardown()


func test_shot_gives_popup_result_and_pip_flash() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(80, 0))
	room.turn.start(&"contact", [e])
	room.turn.rng.seed = 1
	var hp := e.hp
	ui.act(&"attack")
	assert_false(ui.popups.is_empty(), "número sobe")
	assert_true(ui.result_t > 0.0 and String(ui.result.text) != "", "linha de resultado")
	if e.hp < hp:
		assert_true(ui.pip_flash.has(e), "gomo que caiu pisca")
	assert_true(ui.messages.visible_text().is_empty(), "no simples, sem a mensagem de cima")
	_teardown()


func test_intent_word_dark_and_lit() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(80, 0))
	room.turn.start(&"contact", [e])
	assert_eq(ui.intent_word_of(e).text, "AVANÇA")
	room.lit = false
	assert_eq(ui.intent_word_of(e).text, "?", "no escuro: ?")
	_teardown()


func test_flee_shows_exit_banner() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(150, 0))
	room.turn.start(&"contact", [e])
	ui.act(&"flee")
	assert_false(room.turn.active)
	assert_true(ui.exit_banner_t > 0.0)
	assert_eq(ui.exit_banner.text, "ESCAPOU")
	_teardown()



## T-111: Esc abre a PAUSA (fora e dentro da luta); na luta, Esc cancela antes o escolhedor de item.
func test_esc_opens_pause() -> void:
	_setup()
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	assert_true(ui._pause_key(esc), "exploração: Esc pausa")
	assert_true(ui.pause.is_open())
	assert_true(ui.is_reading(), "pausa bloqueia o jogo")
	assert_false(ui.open_pause(), "já aberta")
	ui.resume()
	assert_false(ui.pause.is_open())
	var e := _enemy(&"common", Vector2(80, 0))
	room.turn.start(&"contact", [e])
	ui.item_choice_open = true
	assert_false(ui._pause_key(esc), "escolhedor aberto: Esc fecha ele antes")
	ui.item_choice_open = false
	assert_true(ui._pause_key(esc), "luta: Esc pausa")
	ui.resume()
	room.turn.abort()
	_teardown()


func test_pause_not_when_dead_or_reading() -> void:
	_setup()
	ui.show_dialogue(["OI"] as Array[String])
	assert_false(ui.open_pause(), "lendo: não pausa")
	ui.reading.close()
	room.player.hp = 0
	assert_false(ui.open_pause(), "morto: tela de morte segue")
	_teardown()
