extends "res://tests/test_case.gd"
## Interface do combate (T-005): o que dá para testar sem tela.

const ALL: Array[StringName] = [&"shoot", &"aim", &"reload", &"push", &"retreat",
	&"item", &"flashlight", &"quiet", &"talk", &"flee"]


func test_chance_to_color_boundaries() -> void:
	var firm := CombatUiLogic.tier_color(&"firm")
	var unc := CombatUiLogic.tier_color(&"uncertain")
	var hard := CombatUiLogic.tier_color(&"hard")
	assert_true(firm != unc and unc != hard and firm != hard, "3 cores distintas")
	assert_eq(CombatUiLogic.chance_color(95), firm)
	assert_eq(CombatUiLogic.chance_color(75), firm, "75 é firme")
	assert_eq(CombatUiLogic.chance_color(74), unc, "74 é incerto")
	assert_eq(CombatUiLogic.chance_color(50), unc, "50 é incerto")
	assert_eq(CombatUiLogic.chance_color(49), hard, "49 é difícil")
	assert_eq(CombatUiLogic.chance_color(5), hard)


func test_tier_words_have_no_numbers() -> void:
	for tier in [&"firm", &"uncertain", &"hard"]:
		var w := UiText.t("turn.tier.%s" % tier)
		assert_false(w.begins_with("turn."), "texto existe: %s" % tier)
		var digits := RegEx.create_from_string("[0-9%]")
		assert_true(digits.search(w) == null, "sem número na mira (decisão 13): " + w)


func test_buttons_all_actions() -> void:
	var b := CombatUiLogic.turn_buttons(ALL)
	assert_eq(b, [&"shoot", &"aim", &"reload", &"use", &"item", &"flashlight", &"quiet", &"flee"] as Array[StringName])


func test_buttons_disappear_when_unavailable() -> void:
	# Vez dos infectados: nenhuma ação, nenhum botão.
	assert_eq(CombatUiLogic.turn_buttons([]).size(), 0)
	# Agarrado típico: atirar, empurrar, lanterna (sem fugir nem quieto).
	var b := CombatUiLogic.turn_buttons([&"shoot", &"push", &"retreat", &"flashlight"])
	assert_eq(b, [&"shoot", &"use", &"flashlight"] as Array[StringName])
	assert_false(b.has(&"flee"))
	assert_false(b.has(&"quiet"))
	assert_false(b.has(&"aim"))


func test_reload_only_with_firearm() -> void:  # T-028
	assert_true(CombatUiLogic.shown_actions(ALL, true).has(&"reload"), "pistola: recarregar fica")
	var melee := CombatUiLogic.shown_actions(ALL, false)
	assert_false(melee.has(&"reload"), "arma branca ou sem arma: recarregar some")
	assert_eq(melee.size(), ALL.size() - 1, "só recarregar sai")
	assert_false(CombatUiLogic.turn_buttons(melee).has(&"reload"))
	assert_false(CombatUiLogic.pc_hint_tokens(melee, true).has(UiText.t("pc.reload")))


func test_use_button_is_contextual() -> void:
	assert_eq(CombatUiLogic.use_action([&"push", &"talk"]), &"push", "empurrar tem prioridade")
	assert_eq(CombatUiLogic.use_action([&"talk"]), &"talk")
	assert_eq(CombatUiLogic.use_action([&"shoot"]), &"")
	assert_true(CombatUiLogic.turn_buttons([&"talk"]).has(&"use"), "USAR aparece para falar")
	assert_eq(CombatUiLogic.button_sub_label(&"use", [&"talk"]), UiText.t("act.talk"))
	assert_eq(CombatUiLogic.button_action(&"use", [&"push"]), &"push")
	assert_eq(CombatUiLogic.button_action(&"aim", [&"shoot"]), &"")


func test_turn_banner() -> void:
	assert_eq(CombatUiLogic.turn_banner(2, &"player"), "RODADA 2 · SUA VEZ")
	assert_eq(CombatUiLogic.turn_banner(3, &"enemies"), "RODADA 3 · ELES AGEM")


func test_start_kinds_have_text() -> void:
	for k in [&"contact", &"ambush", &"surprise"]:
		assert_false(CombatUiLogic.start_title(k).begins_with("turn."), String(k))
		assert_false(CombatUiLogic.start_sub(k).begins_with("turn."), String(k))
	assert_eq(CombatUiLogic.start_color(&"ambush"), CombatUiLogic.BAD_COLOR)


func test_player_messages() -> void:
	var dry := CombatUiLogic.player_message({action = &"shoot", ok = true, dry = true})
	assert_eq(dry.text, UiText.t("msg.dry"))
	var hit := CombatUiLogic.player_message({action = &"shoot", ok = true, hit = true, tier = &"uncertain", downed = true})
	assert_true(hit.text.begins_with(UiText.t("msg.hit")))
	assert_true(hit.text.contains(UiText.t("msg.downed")))
	assert_eq(hit.color, CombatUiLogic.tier_color(&"uncertain"))
	var grab := CombatUiLogic.player_message({action = &"reload", ok = true, loaded = 3, grab_penalty = 10})
	assert_true(grab.text.contains("+3"), grab.text)
	assert_true(grab.text.contains("-10"), grab.text)
	var heal := CombatUiLogic.player_message({action = &"item", ok = true, item = &"medkit", heal = 75})
	assert_true(heal.text.contains("75"), heal.text)
	var auto := CombatUiLogic.player_message({action = &"reload", ok = true, loaded = 6, auto_reload = true})
	assert_true(auto.text.begins_with(UiText.t("msg.auto_reload")), auto.text)
	assert_true(auto.text.contains("+6"), auto.text)


func test_enemy_message() -> void:
	assert_eq(CombatUiLogic.enemy_message(&"common", &"grab", 15), "COMUM AGARRA -15")
	assert_eq(CombatUiLogic.enemy_message(&"runner", &"scream", 0), "CORREDOR GRITA")


func test_messages_do_not_stack() -> void:
	var q := MessageQueue.new()
	q.push("A")
	q.push("B")
	q.push("C")
	assert_eq(q.visible_text(), "A", "uma por vez, no lugar fixo")
	q.tick(5.0)
	assert_eq(q.visible_text(), "B", "fila: a próxima depois")
	q.tick(5.0)
	q.tick(5.0)
	assert_eq(q.visible_text(), "", "acaba a fila")


func test_messages_queue_limit_and_group() -> void:
	var q := MessageQueue.new()
	q.push("JOGADOR")
	q.push("COMUM AVANÇA", Color.WHITE, "e1")
	q.push("CORREDOR GRITA", Color.WHITE, "e1")
	assert_eq(q.pending.size(), 1, "mesma fase dos infectados vira uma linha")
	assert_eq(q.pending[0].text, "COMUM AVANÇA · CORREDOR GRITA")
	for i in 10:
		q.push("M%d" % i)
	assert_true(q.pending.size() <= MessageQueue.MAX_PENDING, "fila curta: descarta as antigas")


func test_messages_speed_up_with_queue() -> void:
	var q := MessageQueue.new()
	q.push("A")
	q.push("B")
	q.tick(MessageQueue.FAST_S + 0.01)
	assert_eq(q.visible_text(), "B", "com fila, cada mensagem dura menos")


func test_font_covers_all_ui_text() -> void:
	for key in UiText.all_keys():
		var s := UiText.t(key)
		for i in s.length():
			var ch := s[i]
			if ch == "{" or ch == "}":
				continue
			assert_true(PixelFont.has_glyph(ch), "sem desenho para '%s' em %s" % [ch, key])


func test_font_glyphs_are_3x5() -> void:
	for ch in PixelFont.GLYPHS:
		assert_eq(String(PixelFont.GLYPHS[ch]).replace(" ", "").length(), 15, "glifo " + ch)
	assert_eq(PixelFont.measure("ABC"), 11)
	assert_eq(PixelFont.measure("AB", 2), 14)


func test_touch_buttons_inside_screen_and_apart() -> void:
	for size in [Vector2(320, 216), Vector2(500, 216)]:
		for safe in [Vector4.ZERO, Vector4(12, 0, 12, 6)]:
			for exploring in [false, true]:
				var rects: Dictionary = CombatUiLogic.button_rects(size, safe, exploring)
				var ids := rects.keys()
				for i in ids.size():
					var r: Rect2 = rects[ids[i]]
					var area := Rect2(Vector2(safe.x, safe.y), size - Vector2(safe.x + safe.z, safe.y + safe.w))
					assert_true(area.encloses(r), "%s dentro da área segura em %s" % [ids[i], size])
					assert_true(r.size.y >= 24.0, "botão grande")
					for j in range(i + 1, ids.size()):
						assert_false(r.intersects(rects[ids[j]]), "%s e %s não se sobrepõem" % [ids[i], ids[j]])
	var turn_rects: Dictionary = CombatUiLogic.button_rects(Vector2(500, 216))
	for b in CombatUiLogic.TURN_BUTTONS:
		assert_true(turn_rects.has(b), "lugar fixo para " + b)


func test_safe_margins() -> void:
	var m := CombatUiLogic.safe_margins(Vector2(2532, 1170), Rect2(141, 0, 2250, 1107), Vector2(500, 216))
	assert_true(m.x >= 26.0 and m.x <= 27.0, str(m))
	assert_eq(m.y, 0.0)
	assert_true(m.w > 0.0)
	assert_eq(CombatUiLogic.safe_margins(Vector2(100, 100), Rect2(), Vector2(10, 10)), Vector4.ZERO)


func test_rotation_needed_only_in_portrait() -> void:
	assert_true(CombatUiLogic.needs_rotation(Vector2(390, 844)))
	assert_false(CombatUiLogic.needs_rotation(Vector2(844, 390)))


func test_edge_point_on_border() -> void:
	var r := Rect2(0, 0, 400, 200)
	var p := CombatUiLogic.edge_point(r, Vector2(1000, 100), 10.0)
	assert_eq(p, Vector2(390, 100))
	var q := CombatUiLogic.edge_point(r, Vector2(200, -500), 10.0)
	assert_eq(q, Vector2(200, 10))


func test_pc_hints_follow_actions() -> void:
	var tokens := CombatUiLogic.pc_hint_tokens([&"shoot", &"push", &"flee"])
	assert_true(tokens.has(UiText.t("pc.shoot")))
	assert_true(tokens.has(UiText.t("pc.push")))
	assert_true(tokens.has(UiText.t("pc.flee")))
	assert_false(tokens.has(UiText.t("pc.quiet")))
	assert_eq(CombatUiLogic.pc_hint_tokens([]).size(), 0)
	for line in CombatUiLogic.wrap_tokens(CombatUiLogic.pc_hint_tokens(ALL), 312):
		assert_true(PixelFont.measure(line) <= 312, "dica cabe em 320 px: " + line)


func test_ui_scene_loads_without_room() -> void:
	var scene: PackedScene = load("res://src/ui/game_ui.tscn")
	assert_not_null(scene)
	var ui = scene.instantiate()
	assert_true(ui is GameUi)
	assert_false(ui.is_bound(), "sem sala: só não faz nada")
	ui.free()


func test_m_n_w_h_distinct() -> void:
	var seen := {}
	for ch in ["M", "N", "W", "H"]:
		var g := String(PixelFont.GLYPHS[ch])
		assert_false(seen.has(g), "glifo repetido: " + ch)
		seen[g] = true
	assert_eq(String(PixelFont.GLYPHS["M"]).left(3), "###", "M com topo cheio")


func test_focus_click_does_not_shoot() -> void:
	var ui := GameUi.new()
	ui.focus_guard = true
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	var move := InputEventMouseMotion.new()
	assert_false(ui.consume_focus_click(move), "movimento não conta")
	assert_true(ui.consume_focus_click(click), "1º clique só dá foco")
	assert_false(ui.consume_focus_click(click), "2º clique vale")
	ui.focus_guard = true
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.pressed = true
	assert_false(ui.consume_focus_click(key))
	assert_false(ui.consume_focus_click(click), "tecla antes: a página já tinha foco")
	ui.free()
