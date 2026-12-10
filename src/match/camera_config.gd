class_name CameraConfig
## Câmera da partida em data/camera.json (T-035): zoom < 1 afasta (0.8 mostra ~25% a mais).
## Arquivo ausente, inválido ou valor fora de ZOOM_MIN–ZOOM_MAX: usa o padrão.

const DEFAULT_PATH := "res://data/camera.json"
const DEFAULT_ZOOM := 0.8
const ZOOM_MIN := 0.25
const ZOOM_MAX := 4.0


## Zoom do arquivo padrão.
static func zoom() -> float:
	return zoom_from_file(DEFAULT_PATH)


static func zoom_from_file(path: String) -> float:
	var parsed: Variant = null
	if FileAccess.file_exists(path):
		parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return zoom_from(parsed if typeof(parsed) == TYPE_DICTIONARY else {})


static func zoom_from(data: Dictionary) -> float:
	var z: Variant = data.get("zoom", DEFAULT_ZOOM)
	if typeof(z) != TYPE_INT and typeof(z) != TYPE_FLOAT:
		return DEFAULT_ZOOM
	var f := float(z)
	return f if f >= ZOOM_MIN and f <= ZOOM_MAX else DEFAULT_ZOOM


## Aplica o zoom na câmera.
static func apply(cam: Camera2D, z := zoom()) -> void:
	cam.zoom = Vector2(z, z)
