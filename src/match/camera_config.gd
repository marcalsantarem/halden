class_name CameraConfig
## Câmera da partida em data/camera.json (T-035): zoom < 1 afasta (0.8 mostra ~25% a mais).
## Arquivo ausente, inválido ou valor fora de ZOOM_MIN–ZOOM_MAX: usa o padrão.

const DEFAULT_PATH := "res://data/camera.json"
const DEFAULT_ZOOM := 0.8
const ZOOM_MIN := 0.25
const ZOOM_MAX := 4.0
## Enquadramento do encontro (T-040): altura do sprite acima do pé, meia largura do sprite,
## margem até a borda e tempo do deslize da câmera.
const SPRITE_TOP_PX := 44.0
const SPRITE_HALF_W := 12.0
const FRAME_MARGIN_PX := 16.0
const FRAME_TWEEN_S := 0.35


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


## Deslocamento da câmera (offset) que centraliza o jogador e os infectados (pés em points)
## sem mudar o zoom. half_view: meia área visível em px do mundo (viewport / zoom / 2). O
## jogador inteiro fica sempre na tela (a margem): se o grupo não cabe, a câmera vai até onde
## dá na direção dele. bounds: limites da câmera (o Camera2D soma o offset depois de prender
## o centro nos limites, então o cálculo parte do centro já preso); vazio = sem limites.
static func frame_offset(player_pos: Vector2, points: Array, half_view: Vector2, margin := FRAME_MARGIN_PX, bounds := Rect2()) -> Vector2:
	var box := _sprite_box(player_pos)
	for p in points:
		box = box.merge(_sprite_box(p))
	var c := box.get_center()
	var lim := (half_view - Vector2(margin, margin)).max(Vector2.ZERO)
	var lx := maxf(0.0, lim.x - SPRITE_HALF_W)
	c.x = clampf(c.x, player_pos.x - lx, player_pos.x + lx)
	c.y = clampf(c.y, player_pos.y - lim.y, player_pos.y + maxf(-lim.y, lim.y - SPRITE_TOP_PX))
	var base := player_pos
	if bounds.has_area():
		c = clamp_center(c, bounds, half_view)
		base = clamp_center(player_pos, bounds, half_view)
	return c - base


## Centro da câmera preso nos limites (como o Camera2D faz).
static func clamp_center(c: Vector2, bounds: Rect2, half_view: Vector2) -> Vector2:
	var lo := bounds.position + half_view
	var hi := bounds.end - half_view
	return Vector2(clampf(c.x, lo.x, maxf(lo.x, hi.x)) if hi.x >= lo.x else bounds.get_center().x,
		clampf(c.y, lo.y, maxf(lo.y, hi.y)) if hi.y >= lo.y else bounds.get_center().y)


static func _sprite_box(foot: Vector2) -> Rect2:
	return Rect2(foot + Vector2(-SPRITE_HALF_W, -SPRITE_TOP_PX), Vector2(SPRITE_HALF_W * 2.0, SPRITE_TOP_PX + 4.0))
