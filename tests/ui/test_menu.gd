extends "res://tests/test_case.gd"
## Menu inicial SALA DE TESTE / CAMPANHA (T-047, T-055).


func _menu() -> MainMenu:
	var m: MainMenu = load("res://src/ui/menu.gd").new()
	return m


func test_scene_is_main_and_loads() -> void:
	var cfg := ConfigFile.new()
	cfg.load("res://project.godot")
	assert_eq(cfg.get_value("application", "run/main_scene"), "res://src/ui/menu.tscn")
	assert_eq(GameUi.MENU_SCENE, "res://src/ui/menu.tscn")
	var scene: PackedScene = load(GameUi.MENU_SCENE)
	assert_not_null(scene, "menu.tscn carrega")
	var node := scene.instantiate()
	assert_true(node is MainMenu)
	assert_not_null(node.get_node_or_null(^"Rotate"), "tela de girar o aparelho")
	node.free()
	assert_true(ResourceLoader.exists(MainMenu.SCENE_TEST_ROOM), "sala de teste existe")
	assert_eq(MainMenu.SCENE_CAMPAIGN, "res://src/core/campanha.tscn")
	assert_eq(MainMenu.OPTIONS, [&"test_room", &"campaign"] as Array[StringName], "sala à esquerda, campanha à direita")


func test_texts() -> void:
	assert_eq(UiText.t("menu.title"), "ASHFORD")
	assert_eq(UiText.t("menu.test_room"), "SALA DE TESTE")
	assert_eq(UiText.t("menu.campaign"), "CAMPANHA")
	assert_eq(UiText.t("menu.soon"), "EM BREVE")
	for k in ["menu.title", "menu.test_room", "menu.campaign", "menu.soon", "menu.hint_pc", "menu.hint_touch"]:
		for ch in UiText.t(k):
			assert_true(PixelFont.has_glyph(ch), "%s: sem desenho para '%s'" % [k, ch])


func test_choose_test_room() -> void:
	var m := _menu()
	assert_true(m.choose(&"test_room"))
	assert_eq(m.pending_scene, MainMenu.SCENE_TEST_ROOM)
	assert_false(m.choose(&"campaign"), "só uma troca de cena")
	m.free()


func test_campaign_missing_shows_soon() -> void:
	var m := _menu()
	m.campaign_scene = "res://nao_existe/campanha.tscn"
	assert_false(m.campaign_available())
	assert_false(m.choose(&"campaign"), "não troca de cena")
	assert_eq(m.pending_scene, "")
	assert_true(m.soon_t > 0.0, "pisca EM BREVE")
	m.free()


func test_campaign_present_goes_there() -> void:
	var m := _menu()
	m.campaign_scene = MainMenu.SCENE_TEST_ROOM  # qualquer cena que exista
	assert_true(m.campaign_available())
	assert_true(m.choose(&"campaign"))
	assert_eq(m.pending_scene, MainMenu.SCENE_TEST_ROOM)
	m.free()


func test_keyboard_selection_wraps() -> void:
	var m := _menu()
	m.has_save = false
	var n := m.options().size()  # SALA, CAMPANHA, OPÇÕES, CRÉDITOS (T-111)
	assert_eq(n, 4)
	assert_eq(m.selected, 0)
	m.move_selection(1)
	assert_eq(m.selected, 1)
	m.move_selection(n - 1)
	assert_eq(m.selected, 0, "dá a volta")
	m.move_selection(-1)
	assert_eq(m.selected, n - 1)
	m.free()


func test_buttons_big_inside_safe_area() -> void:
	for size in [Vector2(384, 216), Vector2(468, 216), Vector2(320, 216)]:
		for safe in [Vector4.ZERO, Vector4(24, 0, 24, 11)]:
			var r := MainMenu.button_rects(size, safe)
			var a: Rect2 = r[&"test_room"]
			var b: Rect2 = r[&"campaign"]
			var usable := Rect2(safe.x, safe.y, size.x - safe.x - safe.z, size.y - safe.y - safe.w)
			assert_true(usable.encloses(a) and usable.encloses(b), "dentro da área segura %s %s" % [size, safe])
			assert_false(a.intersects(b), "lado a lado")
			assert_true(a.size.x >= 100 and a.size.y >= 40, "botão grande para o polegar")
			assert_true(PixelFont.measure(UiText.t("menu.test_room"), 2) <= a.size.x - 8, "rótulo cabe")
			assert_true(PixelFont.measure(UiText.t("menu.campaign"), 2) <= b.size.x - 8, "rótulo cabe")


func test_tap_and_click_choose() -> void:
	var m := _menu()
	var r := MainMenu.button_rects(Vector2(384, 216))
	assert_false(m.press_at(Vector2(2, 2)), "fora dos botões")
	assert_eq(m.pending_scene, "")
	m.campaign_scene = "res://nao_existe/campanha.tscn"
	assert_true(m.press_at((r[&"campaign"] as Rect2).get_center()))
	assert_eq(m.selected, 1)
	assert_eq(m.pending_scene, "", "campanha ausente não troca")
	assert_true(m.press_at((r[&"test_room"] as Rect2).get_center()))
	assert_eq(m.pending_scene, MainMenu.SCENE_TEST_ROOM)
	m.free()


# --- T-106: REINICIAR SAVE ---

const TEST_SAVE := "user://test_menu_reset.save"


func _menu_with_save() -> MainMenu:
	SaveState.write_file(TEST_SAVE, {"version": SaveState.VERSION, "mapa": "ruas", "world": {"bau": {"balas": 12}}})
	var m := _menu()
	m.save_path = TEST_SAVE
	m.refresh_save()
	return m


func test_reset_texts() -> void:
	assert_eq(UiText.t("menu.reset"), "REINICIAR SAVE")
	assert_eq(UiText.t("menu.reset_ask"), "APAGAR O PROGRESSO?")
	assert_eq(UiText.t("menu.yes"), "SIM")
	assert_eq(UiText.t("menu.no"), "NÃO")
	for k in ["menu.reset", "menu.reset_ask", "menu.reset_sub", "menu.yes", "menu.no"]:
		assert_false(UiText.t(k).contains("…"), "%s sem reticências" % k)
		for ch in UiText.t(k):
			assert_true(PixelFont.has_glyph(ch), "%s: sem desenho para '%s'" % [k, ch])


func test_reset_hidden_without_save() -> void:
	SaveState.delete_file(TEST_SAVE)
	var m := _menu()
	m.save_path = TEST_SAVE
	m.refresh_save()
	assert_false(m.has_save)
	assert_false(m.options().has(MainMenu.RESET), "sem save: sem REINICIAR")
	var r := MainMenu.button_rects(Vector2(384, 216))
	assert_eq(m.option_at((r[MainMenu.RESET] as Rect2).get_center()), &"", "botão some")
	assert_false(m.choose(MainMenu.RESET))
	assert_false(m.confirming, "sem save não pergunta")
	m.free()


func test_reset_shown_with_save() -> void:
	var m := _menu_with_save()
	assert_true(m.has_save)
	assert_eq(m.options().size(), 5)
	assert_eq(m.options()[4], MainMenu.RESET)
	m.move_selection(-1)
	assert_eq(m.options()[m.selected], MainMenu.RESET, "teclado chega nele")
	m.free()
	SaveState.delete_file(TEST_SAVE)


func test_reset_no_keeps_save() -> void:
	var m := _menu_with_save()
	assert_false(m.choose(MainMenu.RESET), "não troca de cena")
	assert_true(m.confirming, "pergunta antes")
	assert_false(m.confirm_yes, "NÃO de partida")
	assert_false(m.answer_reset(false))
	assert_false(m.confirming)
	assert_true(FileAccess.file_exists(TEST_SAVE), "NÃO mantém o save")
	assert_true(m.has_save)
	m.free()
	SaveState.delete_file(TEST_SAVE)


func test_reset_yes_deletes_and_refreshes() -> void:
	var m := _menu_with_save()
	m.selected = 4
	m.choose(MainMenu.RESET)
	assert_true(m.answer_reset(true))
	assert_false(FileAccess.file_exists(TEST_SAVE), "save (com o baú) apagado")
	assert_false(CampaignWorld.has_save(TEST_SAVE))
	assert_false(m.has_save)
	assert_false(m.options().has(MainMenu.RESET), "o botão some")
	assert_true(m.selected < m.options().size(), "foco válido")
	m.free()


func test_reset_keyboard_flow() -> void:
	var m := _menu_with_save()
	m.selected = 4
	m.choose(m.options()[m.selected])
	assert_true(m.confirming)
	var right := InputEventAction.new()
	right.action = &"ui_right"
	right.pressed = true
	assert_true(m._confirm_key(right))
	assert_true(m.confirm_yes, "seta troca para SIM")
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	assert_true(m._confirm_key(esc))
	assert_false(m.confirming, "Esc nega")
	assert_true(m.has_save)
	m.choose(MainMenu.RESET)
	m._confirm_key(right)
	var ok := InputEventAction.new()
	ok.action = &"ui_accept"
	ok.pressed = true
	assert_true(m._confirm_key(ok))
	assert_false(m.has_save, "Enter no SIM apaga")
	m.free()
	SaveState.delete_file(TEST_SAVE)


func test_reset_tap_flow() -> void:
	for size in [Vector2(384, 216), Vector2(320, 216)]:
		var m := _menu_with_save()
		var r := MainMenu.button_rects(size)
		var c := MainMenu.confirm_rects(size)
		m.size_override = size
		assert_true(m.press_at((r[MainMenu.RESET] as Rect2).get_center()), "toque no botão")
		assert_true(m.confirming)
		assert_true(m.press_at(Vector2(1, 1)), "toque fora da caixa é engolido")
		assert_true(m.confirming, "e não responde")
		assert_true(m.press_at((c[MainMenu.NO] as Rect2).get_center()))
		assert_true(m.has_save, "NÃO mantém")
		m.press_at((r[MainMenu.RESET] as Rect2).get_center())
		assert_true(m.press_at((c[MainMenu.YES] as Rect2).get_center()))
		assert_false(m.has_save, "SIM apaga (%s)" % size)
		assert_eq(m.pending_scene, "", "não troca de cena")
		m.free()
	SaveState.delete_file(TEST_SAVE)


func test_reset_layout() -> void:
	for size in [Vector2(384, 216), Vector2(468, 216), Vector2(320, 216)]:
		for safe in [Vector4.ZERO, Vector4(24, 0, 24, 11)]:
			var r := MainMenu.button_rects(size, safe)
			var b: Rect2 = r[MainMenu.RESET]
			var usable := Rect2(safe.x, safe.y, size.x - safe.x - safe.z, size.y - safe.y - safe.w)
			assert_true(usable.encloses(b), "dentro da área segura %s %s" % [size, safe])
			assert_false(b.intersects(r[&"test_room"]) or b.intersects(r[&"campaign"]), "não cobre os outros")
			assert_true(b.end.y <= size.y - safe.w - 16.0, "não cobre a dica")
			assert_true(PixelFont.measure(UiText.t("menu.reset")) <= b.size.x - 8, "rótulo cabe")
			var c := MainMenu.confirm_rects(size, safe)
			var box: Rect2 = c[&"box"]
			assert_true(usable.encloses(box), "caixa dentro")
			for o in [MainMenu.YES, MainMenu.NO]:
				assert_true(box.encloses(c[o]), "botão na caixa")
				assert_true((c[o] as Rect2).size.y >= 32, "grande para o polegar")
			assert_false((c[MainMenu.YES] as Rect2).intersects(c[MainMenu.NO]))
