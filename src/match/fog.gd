class_name Fog
extends Node2D
## Neblina do dia (T-062): véu leve sobre a tela (numa CanvasLayer, como a chuva), mais denso
## nas bordas de cima e de baixo, e poucas faixas largas que andam devagar. Só polígonos com
## cor por vértice (barato no celular). Valores em data/luz.json "neblina".

var cfg: Dictionary = LightConfig.DEFAULTS["neblina"]
var _t := 0.0


func _ready() -> void:
	cfg = LightConfig.get_default().get("neblina", cfg)
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m
	z_index = 59  # logo abaixo da chuva


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


## Faixas: [y do meio, altura] em px de tela, deslocadas com o tempo (testável).
static func bands(size: Vector2, n: int, t: float, speed: float) -> Array:
	var out: Array = []
	for i in n:
		var h := size.y * 0.35
		var y := fposmod(size.y * (float(i) + 0.5) / maxf(1.0, float(n)) + t * speed * (1.0 + 0.3 * i), size.y + h) - h * 0.5
		out.append([y, h])
	return out


func _draw() -> void:
	var s := get_viewport_rect().size
	var c := LightConfig.color(cfg.get("cor", [0.8, 0.8, 0.8]))
	var mid := Color(c, float(cfg.get("alfa", 0.12)))
	var edge := Color(c, float(cfg.get("alfa_borda", 0.3)))
	var h := s.y * 0.5
	_vgrad(0.0, h, s.x, edge, mid)
	_vgrad(h, s.y, s.x, mid, edge)
	var band := Color(c, float(cfg.get("alfa_faixa", 0.1)))
	for b in bands(s, int(cfg.get("faixas", 3)), _t, float(cfg.get("velocidade_px", 6.0))):
		var y: float = b[0]
		var bh: float = b[1]
		_vgrad(y - bh * 0.5, y, s.x, Color(c, 0.0), band)
		_vgrad(y, y + bh * 0.5, s.x, band, Color(c, 0.0))


func _vgrad(y0: float, y1: float, w: float, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(w, y0), Vector2(w, y1), Vector2(0, y1)]),
		PackedColorArray([top, top, bottom, bottom]))
