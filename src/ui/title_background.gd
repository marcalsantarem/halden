class_name TitleBackground
## Fundo animado da tela de título (T-111), só com desenho por script: céu noturno em faixas,
## lua na névoa, silhueta do bairro com a igreja da colina, janelas que piscam, névoa andando,
## chuva e um relâmpago de vez em quando. Determinístico pelo tempo (sem aleatório por quadro).

const SKY := [Color(0.03, 0.03, 0.05), Color(0.04, 0.045, 0.07), Color(0.05, 0.06, 0.085), Color(0.06, 0.07, 0.095)]
const HILL := Color(0.025, 0.028, 0.04)
const HOUSES := Color(0.015, 0.016, 0.024)
const WINDOW := Color(0.85, 0.62, 0.3)
const RAIN := Color(0.55, 0.6, 0.7, 0.35)
const FOG := Color(0.5, 0.55, 0.65)
const RAIN_DROPS := 70
const FLASH_EVERY := 11.0  # s entre relâmpagos

## Casas: x relativo (0..1), largura, altura (px), telhado (px).
const BLOCKS := [
	[0.0, 34, 30, 10], [0.08, 26, 22, 8], [0.15, 38, 36, 12], [0.26, 30, 26, 9],
	[0.62, 32, 28, 10], [0.71, 40, 34, 12], [0.82, 28, 24, 8], [0.9, 40, 32, 11],
]


static func flash(t: float) -> float:
	var ph := fmod(t, FLASH_EVERY)
	if ph < 0.08 or (ph > 0.16 and ph < 0.22):
		return 1.0
	if ph < 0.6:
		return maxf(0.0, 0.5 - ph)
	return 0.0


static func draw(ci: CanvasItem, s: Vector2, t: float) -> void:
	var fl := flash(t)
	# Céu em faixas (pixel art, sem degradê liso).
	var band := ceilf(s.y * 0.7 / SKY.size())
	for i in SKY.size():
		ci.draw_rect(Rect2(0, i * band, s.x, band + 1), (SKY[i] as Color).lerp(Color(0.35, 0.38, 0.48), fl * 0.5))
	ci.draw_rect(Rect2(0, SKY.size() * band, s.x, s.y), (SKY[SKY.size() - 1] as Color).lerp(Color(0.3, 0.32, 0.4), fl * 0.4))
	# Lua atrás da névoa.
	var moon := Vector2(s.x * 0.8, s.y * 0.16)
	ci.draw_circle(moon, 14, Color(0.6, 0.62, 0.66, 0.08))
	ci.draw_circle(moon, 9, Color(0.75, 0.75, 0.72, 0.55))
	ci.draw_circle(moon + Vector2(3, -2), 8, (SKY[1] as Color).lerp(Color(0.35, 0.38, 0.48), fl * 0.5))
	var ground := s.y * 0.78
	# Colina com a igreja no meio.
	var cx := s.x * 0.47
	var hill := PackedVector2Array([Vector2(cx - 120, ground), Vector2(cx - 50, ground - 22), Vector2(cx + 40, ground - 26),
			Vector2(cx + 130, ground)])
	ci.draw_colored_polygon(hill, HILL)
	_church(ci, Vector2(cx, ground - 24), t)
	# Casas.
	for b in BLOCKS:
		var x: float = roundf(float(b[0]) * s.x)
		var w: float = b[1]
		var h: float = b[2]
		var roof: float = b[3]
		var r := Rect2(x, ground - h, w, h)
		ci.draw_rect(r, HOUSES)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 2, r.position.y), Vector2(x + w / 2.0, r.position.y - roof),
				Vector2(x + w + 2, r.position.y)]), HOUSES)
		var lit := fmod(t * 0.3 + float(b[0]) * 7.0, 3.0) < 2.2  # luz acende e apaga devagar
		var k := int(float(b[0]) * 100.0) % 3
		if k == 0 or (k == 1 and lit):
			var flick := 0.55 + 0.25 * sin(t * 9.0 + x) if k == 0 else 0.7
			ci.draw_rect(Rect2(x + w * 0.3, r.position.y + 6, 3, 4), Color(WINDOW, flick))
	ci.draw_rect(Rect2(0, ground, s.x, s.y - ground), HOUSES)
	# Poste com luz fraca à esquerda.
	var px := roundf(s.x * 0.38)
	ci.draw_rect(Rect2(px, ground - 30, 1, 30), Color(0.08, 0.08, 0.1))
	var lamp := 0.5 + 0.5 * float(fmod(t, 4.3) > 0.15)  # pisca de vez em quando
	ci.draw_circle(Vector2(px + 1, ground - 30), 10, Color(WINDOW, 0.06 * lamp))
	ci.draw_rect(Rect2(px - 1, ground - 31, 4, 2), Color(WINDOW, 0.8 * lamp))
	# Névoa: faixas largas que andam devagar.
	for i in 4:
		var y := ground - 14 + i * 7
		var off := fmod(t * (4.0 + i * 2.0) + i * 97.0, s.x + 240.0) - 240.0
		var a := 0.018 + 0.008 * i
		for k in 4:  # bordas mais ralas que o meio
			var inset := k * 30.0
			ci.draw_rect(Rect2(off + inset, y + k, 240 - inset * 2, 6 - k), Color(FOG, a))
	# Chuva.
	for i in RAIN_DROPS:
		var sd := float((i * 7919) % 1000) / 1000.0
		var speed := 160.0 + sd * 80.0
		var x0 := fmod(sd * 1.37 * s.x + i * 13.0, s.x + 40.0)
		var y0 := fmod(t * speed + sd * s.y * 3.0, s.y + 20.0) - 10.0
		var x := fmod(x0 - (y0 * 0.25), s.x + 40.0) - 20.0
		ci.draw_line(Vector2(x, y0), Vector2(x - 2, y0 + 6), RAIN, 1.0)
	if fl > 0.0:
		ci.draw_rect(Rect2(Vector2.ZERO, s), Color(0.8, 0.85, 1.0, 0.12 * fl))


static func _church(ci: CanvasItem, base: Vector2, t: float) -> void:
	var c := Color(0.012, 0.013, 0.02)
	var body := Rect2(base.x - 22, base.y - 22, 44, 22)
	ci.draw_rect(body, c)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(body.position.x - 3, body.position.y), Vector2(base.x, body.position.y - 12),
			Vector2(body.end.x + 3, body.position.y)]), c)
	var tower := Rect2(base.x + 8, base.y - 52, 12, 52)
	ci.draw_rect(tower, c)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(tower.position.x - 2, tower.position.y), Vector2(tower.get_center().x, tower.position.y - 18),
			Vector2(tower.end.x + 2, tower.position.y)]), c)
	ci.draw_rect(Rect2(tower.get_center().x, tower.position.y - 26, 1, 7), c)
	ci.draw_rect(Rect2(tower.get_center().x - 2, tower.position.y - 24, 5, 1), c)
	# Vitral com luz vermelha que pulsa.
	var a := 0.35 + 0.2 * sin(t * 1.3)
	ci.draw_rect(Rect2(tower.get_center().x - 1, tower.position.y + 10, 3, 5), Color(0.7, 0.14, 0.1, a))
