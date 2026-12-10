extends "res://tests/test_case.gd"
## Zoom da câmera em data/camera.json (T-035).


func test_reads_zoom_from_json() -> void:
	assert_eq(CameraConfig.zoom(), 0.8, "data/camera.json")


func test_fallbacks() -> void:
	assert_eq(CameraConfig.zoom_from({}), CameraConfig.DEFAULT_ZOOM)
	assert_eq(CameraConfig.zoom_from({"zoom": "x"}), CameraConfig.DEFAULT_ZOOM)
	assert_eq(CameraConfig.zoom_from({"zoom": 0.0}), CameraConfig.DEFAULT_ZOOM, "fora da faixa")
	assert_eq(CameraConfig.zoom_from({"zoom": 1}), 1.0)
	assert_eq(CameraConfig.zoom_from_file("res://nao_existe.json"), CameraConfig.DEFAULT_ZOOM)


func test_apply_sets_camera_zoom() -> void:
	var cam := Camera2D.new()
	CameraConfig.apply(cam, 0.8)
	assert_eq(cam.zoom, Vector2(0.8, 0.8))
	cam.free()
