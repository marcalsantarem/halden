class_name PixelFont
## Fonte pixel própria 3×5 (GDD 8.5), desenhada com retângulos: sem arquivo de fonte.
## Só maiúsculas (o texto é convertido); acentos do pt-BR ficam nas 2 linhas acima da letra.

const GLYPH_W := 3
const GLYPH_H := 5
const ADVANCE := 4  # largura + 1 de espaço
const LINE_H := 8  # 2 de acento + 5 + 1
const TOP := 2  # deslocamento da letra dentro da linha (espaço do acento)

## Linhas de 3 px separadas por espaço, de cima para baixo.
const GLYPHS := {
	"A": ".#. #.# ### #.# #.#",
	"B": "##. #.# ##. #.# ##.",
	"C": ".## #.. #.. #.. .##",
	"D": "##. #.# #.# #.# ##.",
	"E": "### #.. ##. #.. ###",
	"F": "### #.. ##. #.. #..",
	"G": ".## #.. #.# #.# .##",
	"H": "#.# #.# ### #.# #.#",
	"I": "### .#. .#. .#. ###",
	"J": "..# ..# ..# #.# .#.",
	"K": "#.# #.# ##. #.# #.#",
	"L": "#.. #.. #.. #.. ###",
	"M": "### ### #.# #.# #.#",
	"N": "##. #.# #.# #.# #.#",
	"O": ".#. #.# #.# #.# .#.",
	"P": "##. #.# ##. #.. #..",
	"Q": ".#. #.# #.# ##. .##",
	"R": "##. #.# ##. #.# #.#",
	"S": ".## #.. .#. ..# ##.",
	"T": "### .#. .#. .#. .#.",
	"U": "#.# #.# #.# #.# ###",
	"V": "#.# #.# #.# #.# .#.",
	"W": "#.# #.# #.# ### ###",
	"X": "#.# #.# .#. #.# #.#",
	"Y": "#.# #.# .#. .#. .#.",
	"Z": "### ..# .#. #.. ###",
	"0": "### #.# #.# #.# ###",
	"1": ".#. ##. .#. .#. ###",
	"2": "##. ..# .#. #.. ###",
	"3": "##. ..# .#. ..# ##.",
	"4": "#.# #.# ### ..# ..#",
	"5": "### #.. ##. ..# ##.",
	"6": ".## #.. ### #.# ###",
	"7": "### ..# .#. .#. .#.",
	"8": "### #.# ### #.# ###",
	"9": "### #.# ### ..# ##.",
	" ": "... ... ... ... ...",
	".": "... ... ... ... .#.",
	",": "... ... ... .#. #..",
	":": "... .#. ... .#. ...",
	";": "... .#. ... .#. #..",
	"!": ".#. .#. .#. ... .#.",
	"?": "##. ..# .#. ... .#.",
	"-": "... ... ### ... ...",
	"+": "... .#. ### .#. ...",
	"/": "..# ..# .#. #.. #..",
	"(": ".#. #.. #.. #.. .#.",
	")": ".#. ..# ..# ..# .#.",
	"%": "#.# ..# .#. #.. #.#",
	"·": "... ... .#. ... ...",
	"'": ".#. .#. ... ... ...",
	"\"": "#.# #.# ... ... ...",
	">": "#.. .#. ..# .#. #..",
	"<": "..# .#. #.. .#. ..#",
	"=": "... ### ... ### ...",
	"_": "... ... ... ... ###",
	"#": "#.# ### #.# ### #.#",
	"*": "#.# .#. #.# ... ...",
	"^": ".#. #.# ... ... ...",
	"º": ".#. #.# .#. ### ...",  # ordinal (Nº), I3 do M4
	"ª": ".## #.# .## ### ...",
}
## Letra base + acento: acute, grave, circ, tilde, ced.
const ACCENTED := {
	"Á": ["A", "acute"], "À": ["A", "grave"], "Â": ["A", "circ"], "Ã": ["A", "tilde"],
	"É": ["E", "acute"], "Ê": ["E", "circ"], "Í": ["I", "acute"], "Ó": ["O", "acute"],
	"Ô": ["O", "circ"], "Õ": ["O", "tilde"], "Ú": ["U", "acute"], "Ü": ["U", "circ"], "Ç": ["C", "ced"],
}
## Pixels do acento (x, y) relativos ao topo da letra.
const MARKS := {
	"acute": [Vector2i(2, -2), Vector2i(1, -1)], "grave": [Vector2i(0, -2), Vector2i(1, -1)],
	"circ": [Vector2i(1, -2), Vector2i(0, -1), Vector2i(2, -1)],
	"tilde": [Vector2i(1, -2), Vector2i(2, -2), Vector2i(0, -1), Vector2i(1, -1)],
	"ced": [Vector2i(1, 5), Vector2i(0, 6)],
}

static var _cache := {}


## O caractere tem desenho (depois de passar para maiúscula)?
static func has_glyph(ch: String) -> bool:
	var c := ch.to_upper()
	return GLYPHS.has(c) or ACCENTED.has(c)


## Largura em px do texto (1 linha) na escala dada.
static func measure(text: String, scale := 1) -> int:
	if text.is_empty():
		return 0
	return (text.length() * ADVANCE - 1) * scale


## Retângulos (em px, escala 1) que formam o caractere; corridas horizontais juntas.
static func glyph_rects(ch: String) -> Array:
	var c := ch.to_upper()
	if _cache.has(c):
		return _cache[c]
	var rects: Array = []
	var base := c
	var mark := ""
	if ACCENTED.has(c):
		base = ACCENTED[c][0]
		mark = ACCENTED[c][1]
	var bits: String = String(GLYPHS.get(base, GLYPHS["?"])).replace(" ", "")
	for y in GLYPH_H:
		var x := 0
		while x < GLYPH_W:
			if bits[y * GLYPH_W + x] == "#":
				var start := x
				while x < GLYPH_W and bits[y * GLYPH_W + x] == "#":
					x += 1
				rects.append(Rect2(start, y, x - start, 1))
			else:
				x += 1
	if mark != "":
		for p in MARKS[mark]:
			rects.append(Rect2(p.x, p.y, 1, 1))
	_cache[c] = rects
	return rects


## Desenha o texto com o topo da linha em pos. shadow: sombra preta 1 px (legível no escuro).
static func draw(ci: CanvasItem, pos: Vector2, text: String, color: Color, scale := 1, shadow := true) -> void:
	var p := pos.floor() + Vector2(0, TOP * scale)
	var up := text.to_upper()
	if shadow:
		_draw_run(ci, p + Vector2(scale, scale), up, Color(0, 0, 0, color.a * 0.85), scale)
	_draw_run(ci, p, up, color, scale)


## Desenha centralizado em x (centro) com o topo da linha em y.
static func draw_centered(ci: CanvasItem, center_x: float, y: float, text: String, color: Color, scale := 1, shadow := true) -> void:
	draw(ci, Vector2(roundf(center_x - measure(text, scale) / 2.0), y), text, color, scale, shadow)


static func _draw_run(ci: CanvasItem, p: Vector2, up: String, color: Color, scale: int) -> void:
	var x := 0.0
	for i in up.length():
		var ch := up[i]
		if ch != " ":
			for r in glyph_rects(ch):
				var rr: Rect2 = r
				ci.draw_rect(Rect2(p + Vector2(x + rr.position.x * scale, rr.position.y * scale), rr.size * scale), color)
		x += ADVANCE * scale
