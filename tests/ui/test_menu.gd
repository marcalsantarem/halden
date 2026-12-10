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
	assert_eq(m.selected, 0)
	m.move_selection(1)
	assert_eq(m.selected, 1)
	m.move_selection(1)
	assert_eq(m.selected, 0)
	m.move_selection(-1)
	assert_eq(m.selected, 1)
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
