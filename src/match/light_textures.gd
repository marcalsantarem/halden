class_name LightTextures
## Texturas de luz geradas em código (sem arte): cone da lanterna e brilho redondo.

static var _cones := {}  # (abertura, queda) -> textura
static var _radial: ImageTexture

const SIZE := 256


## Cone apontando para +X, com origem no centro da textura. falloff < 1: luz chega mais longe.
static func cone(half_angle: float, falloff := 0.7) -> ImageTexture:
	var key := Vector2(half_angle, falloff)
	if _cones.has(key):
		return _cones[key]
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var c := Vector2(SIZE, SIZE) * 0.5
	for y in SIZE:
		for x in SIZE:
			var v := Vector2(x + 0.5, y + 0.5) - c
			var d := v.length() / (SIZE * 0.5)
			if d >= 1.0:
				continue
			var edge := clampf((half_angle - absf(v.angle())) / 0.14, 0.0, 1.0)
			var fall := pow(1.0 - d, falloff)
			var core := clampf(1.0 - d * 9.0, 0.0, 1.0) * 0.5  # brilho junto à mão
			img.set_pixel(x, y, Color(1, 1, 1, clampf(edge * fall + core, 0.0, 1.0)))
	var tex := ImageTexture.create_from_image(img)
	_cones[key] = tex
	return tex


## Brilho redondo com queda suave.
static func radial() -> ImageTexture:
	if _radial:
		return _radial
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n, n) * 0.5
	for y in n:
		for x in n:
			var d := (Vector2(x + 0.5, y + 0.5) - c).length() / (n * 0.5)
			img.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - d, 0.0, 1.0), 1.4)))
	_radial = ImageTexture.create_from_image(img)
	return _radial
