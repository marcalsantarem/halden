extends "res://tests/test_case.gd"
## T-112: tela "FIM DO ATO I" (ActEnd), marca no save e CAMPANHA do título com o ato concluído.

const TEST_SAVE := "user://test_t112.save"


func _menu() -> MainMenu:
	var m: MainMenu = load("res://src/ui/menu.gd").new()
	m.save_path = TEST_SAVE
	m.campaign_scene = MainMenu.SCENE_TEST_ROOM  # qualquer cena que exista
	return m


func test_texts_have_glyphs() -> void:
	assert_eq(UiText.t("act_end.title"), "FIM DO ATO I")
	for k in ["act_end.title", "act_end.saved", "act_end.soon", "act_end.hint_pc", "act_end.hint_touch"]:
		assert_true(UiText.t(k) != k, "chave %s existe" % k)
		for ch in UiText.t(k):
			assert_true(PixelFont.has_glyph(ch), "%s: sem desenho para '%s'" % [k, ch])


func test_texts_fit_216() -> void:
	for w in [320.0, 384.0]:
		assert_true(PixelFont.measure(UiText.t("act_end.title"), 2) <= w - 16.0, "título cabe")
		for k in ["act_end.saved", "act_end.soon", "act_end.hint_pc", "act_end.hint_touch"]:
			assert_true(PixelFont.measure(UiText.t(k)) <= w - 16.0, "%s cabe em %d" % [k, w])


func test_mark_done_keeps_save() -> void:
	SaveState.delete_file(TEST_SAVE)
	assert_false(ActEnd.is_done(TEST_SAVE), "sem save")
	var snap := {"version": SaveState.VERSION, "mapa": "igreja", "player": {"items": {"pistola": 1}}}
	SaveState.write_file(TEST_SAVE, snap)
	assert_false(ActEnd.is_done(TEST_SAVE))
	assert_true(ActEnd.mark_done(TEST_SAVE))
	var back := SaveState.read_file(TEST_SAVE)
	assert_true(ActEnd.is_done(TEST_SAVE), "marcado")
	assert_eq(back.get("mapa"), "igreja", "mapa mantido")
	assert_eq(int(back["player"]["items"]["pistola"]), 1, "inventário mantido")
	SaveState.delete_file(TEST_SAVE)
	assert_true(ActEnd.mark_done(TEST_SAVE), "sem save: cria só com a marca")
	assert_true(ActEnd.is_done(TEST_SAVE))
	SaveState.delete_file(TEST_SAVE)


func test_menu_campaign_with_act_done_shows_end() -> void:
	SaveState.delete_file(TEST_SAVE)
	SaveState.write_file(TEST_SAVE, {"version": SaveState.VERSION, "mapa": "igreja"})
	var m := _menu()
	m.refresh_save()
	assert_true(m.has_save)
	assert_false(m.act_done, "ato em andamento")
	ActEnd.mark_done(TEST_SAVE)
	m.refresh_save()
	assert_true(m.act_done)
	assert_false(m.choose(&"campaign"), "não abre a partida")
	assert_eq(m.pending_scene, "")
	assert_eq(m.screen, MainMenu.Screen.ACT_END, "tela de fim")
	m.back_to_main()
	assert_eq(m.screen, MainMenu.Screen.ACT_END, "toque logo no começo não fecha")
	m.act_end_t = MainMenu.ACT_END_MIN_S
	m.size_override = Vector2(384, 216)
	assert_true(m.press_at(Vector2(10, 10)), "toque em qualquer lugar")
	assert_eq(m.screen, MainMenu.Screen.MAIN, "volta ao título")
	assert_true(FileAccess.file_exists(TEST_SAVE), "save continua")
	m.free()
	SaveState.delete_file(TEST_SAVE)


func test_reset_clears_act_done() -> void:
	SaveState.delete_file(TEST_SAVE)
	SaveState.write_file(TEST_SAVE, {"version": SaveState.VERSION, "mapa": "igreja"})
	ActEnd.mark_done(TEST_SAVE)
	var m := _menu()
	m.refresh_save()
	assert_true(m.small_options().has(MainMenu.RESET), "REINICIAR SAVE aparece")
	m.choose(MainMenu.RESET)
	assert_true(m.answer_reset(true))
	assert_false(FileAccess.file_exists(TEST_SAVE), "apaga tudo")
	assert_false(m.act_done)
	assert_true(m.choose(&"campaign"), "CAMPANHA recomeça")
	m.free()

