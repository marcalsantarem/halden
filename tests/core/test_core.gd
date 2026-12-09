extends "res://tests/test_case.gd"

const Display := preload("res://src/core/display.gd")


func test_main_scene_loads() -> void:
	var scene: PackedScene = load("res://src/core/main.tscn")
	assert_not_null(scene, "main.tscn não carregou")
	var node := scene.instantiate()
	assert_eq(node.name, &"Main")
	node.free()


func test_display_keeps_216_height_and_integer_scale() -> void:
	var r: Dictionary = Display.compute(Vector2i(1920, 1080))
	assert_eq(r["scale"], 5)
	assert_eq(r["size"], Vector2i(384, 216))
	r = Display.compute(Vector2i(2400, 1080))  # celular 20:9
	assert_eq(r["size"], Vector2i(480, 216))
	r = Display.compute(Vector2i(3440, 1440))  # ultrawide: largura limitada a 500
	assert_eq(r["size"], Vector2i(500, 216))
	r = Display.compute(Vector2i(1024, 768))  # 4:3: largura mínima 320
	assert_eq(r["size"], Vector2i(341, 216))


func test_display_portrait_then_landscape_uses_full_width() -> void:
	var r: Dictionary = Display.compute(Vector2i(390, 844))  # celular em pé
	assert_eq(r["size"], Vector2i(390, 216))
	r = Display.compute(Vector2i(844, 390))  # girado: igual a abrir em paisagem
	assert_eq(r["scale"], 1)
	assert_eq(r["size"], Vector2i(500, 216))
