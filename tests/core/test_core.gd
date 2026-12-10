extends "res://tests/test_case.gd"

const Display := preload("res://src/core/display.gd")


func test_test_room_scene_loads() -> void:
	var scene: PackedScene = load("res://src/core/sala_teste.tscn")
	assert_not_null(scene, "sala_teste.tscn não carregou")
	var node := scene.instantiate()
	assert_eq(node.name, &"SalaTeste")
	node.free()


func test_no_2d_view_left() -> void:
	for path in ["res://src/core/main.tscn", "res://src/core/main_iso.tscn",
			"res://src/match/iso/test_room_iso.tscn", "res://src/match/floor.gd",
			"res://assets/sprites/protagonista_32x48.json", "res://assets/sprites/infectado_comum_32x48.json"]:
		assert_false(FileAccess.file_exists(path), "removido: %s" % path)


func test_display_keeps_216_height_and_fills_wide_screens() -> void:
	var r: Dictionary = Display.compute(Vector2i(1920, 1080))
	assert_eq(r["scale"], 5.0)
	assert_eq(r["size"], Vector2i(384, 216))
	r = Display.compute(Vector2i(2400, 1080))  # celular 20:9
	assert_eq(r["size"], Vector2i(480, 216))
	r = Display.compute(Vector2i(2000, 924))  # celular largo
	assert_eq(r["size"], Vector2i(467, 216))
	r = Display.compute(Vector2i(2560, 1080))  # 21:9: sem teto de largura
	assert_eq(r["size"], Vector2i(512, 216))
	r = Display.compute(Vector2i(3840, 1080))  # 32:9
	assert_eq(r["size"], Vector2i(768, 216))
	r = Display.compute(Vector2i(1280, 720))  # escala não inteira
	assert_eq(r["size"], Vector2i(384, 216))
	assert_true(absf(r["scale"] - 3.333) < 0.001)
	r = Display.compute(Vector2i(1024, 768))  # 4:3: largura mínima 320
	assert_eq(r["size"], Vector2i(320, 216))


func test_display_portrait_then_landscape_uses_full_width() -> void:
	var r: Dictionary = Display.compute(Vector2i(390, 844))  # celular em pé
	assert_eq(r["size"], Vector2i(320, 216))
	r = Display.compute(Vector2i(844, 390))  # girado: igual a abrir em paisagem
	assert_true(absf(r["scale"] - 1.806) < 0.001)
	assert_eq(r["size"], Vector2i(467, 216))
