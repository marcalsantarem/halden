extends "res://tests/test_case.gd"
## Menu inicial 2D/ISOMÉTRICO (T-047, decisão 30).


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
	assert_true(ResourceLoader.exists(MainMenu.SCENE_2D), "2D existe")


func test_texts() -> void:
	assert_eq(UiText.t("menu.title"), "ASHFORD")
	assert_eq(UiText.t("menu.mode_2d"), "2D")
	assert_eq(UiText.t("menu.mode_iso"), "ISOMÉTRICO")
	assert_eq(UiText.t("menu.soon"), "EM BREVE")
	for k in ["menu.title", "menu.mode_2d", "menu.mode_iso", "menu.soon", "menu.hint_pc", "menu.hint_touch"]:
		for ch in UiText.t(k):
			assert_true(PixelFont.has_glyph(ch), "%s: sem desenho para '%s'" % [k, ch])


func test_choose_2d() -> void:
	var m := _menu()
	assert_true(m.choose(&"2d"))
	assert_eq(m.pending_scene, MainMenu.SCENE_2D)
	assert_false(m.choose(&"iso"), "só uma troca de cena")
	m.free()


func test_iso_missing_shows_soon() -> void:
	var m := _menu()
	m.iso_scene = "res://nao_existe/main_iso.tscn"
	assert_false(m.iso_available())
	assert_false(m.choose(&"iso"), "não troca de cena")
	assert_eq(m.pending_scene, "")
	assert_true(m.soon_t > 0.0, "pisca EM BREVE")
	m.free()


func test_iso_present_goes_there() -> void:
	var m := _menu()
	m.iso_scene = MainMenu.SCENE_2D  # qualquer cena que exista
	assert_true(m.iso_available())
	assert_true(m.choose(&"iso"))
	assert_eq(m.pending_scene, MainMenu.SCENE_2D)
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
			var a: Rect2 = r[&"2d"]
			var b: Rect2 = r[&"iso"]
			var usable := Rect2(safe.x, safe.y, size.x - safe.x - safe.z, size.y - safe.y - safe.w)
			assert_true(usable.encloses(a) and usable.encloses(b), "dentro da área segura %s %s" % [size, safe])
			assert_false(a.intersects(b), "lado a lado")
			assert_true(a.size.x >= 100 and a.size.y >= 40, "botão grande para o polegar")
			assert_true(PixelFont.measure(UiText.t("menu.mode_iso"), 2) <= b.size.x - 8, "rótulo cabe")


func test_tap_and_click_choose() -> void:
	var m := _menu()
	var r := MainMenu.button_rects(Vector2(384, 216))
	assert_false(m.press_at(Vector2(2, 2)), "fora dos botões")
	assert_eq(m.pending_scene, "")
	m.iso_scene = "res://nao_existe/main_iso.tscn"
	assert_true(m.press_at((r[&"iso"] as Rect2).get_center()))
	assert_eq(m.selected, 1)
	assert_eq(m.pending_scene, "", "isométrico ausente não troca")
	assert_true(m.press_at((r[&"2d"] as Rect2).get_center()))
	assert_eq(m.pending_scene, MainMenu.SCENE_2D)
	m.free()
