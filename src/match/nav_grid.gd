class_name NavGrid
extends RefCounted
## Navegação simples (T-025): grade A* (AStarGrid2D) sobre os retângulos de parede, com
## folga do raio do infectado. Só dados, sem física: barata no celular e testável fora da
## árvore. path() devolve o caminho já enxugado (pula pontos com linha livre); step() anda
## até max_px ao longo dele.

const CELL := 8.0

var grid := AStarGrid2D.new()
var area := Rect2()
var clearance := 6.0
var _blocks: Array[Rect2] = []  # paredes alargadas pela folga


## Monta a grade: área do mundo, paredes (Rect2) e folga em px (raio do ator + margem).
func build(world_rect: Rect2, walls: Array, p_clearance := 6.0) -> void:
	area = world_rect
	clearance = p_clearance
	_blocks.clear()
	for r in walls:
		_blocks.append((r as Rect2).grow(clearance))
	grid.region = Rect2i(0, 0, int(ceil(area.size.x / CELL)), int(ceil(area.size.y / CELL)))
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = area.position + Vector2(CELL, CELL) * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for x in grid.region.size.x:
		for y in grid.region.size.y:
			var c := Vector2i(x, y)
			grid.set_point_solid(c, _blocked(grid.get_point_position(c)))


func _blocked(p: Vector2) -> bool:
	for b in _blocks:
		if b.has_point(p):
			return true
	return false


## Linha reta livre de a até b (sem cruzar parede alargada).
func clear(a: Vector2, b: Vector2) -> bool:
	for blk in _blocks:
		# Começa colado na parede (dentro da folga): só a parede de verdade bloqueia.
		var r := blk.grow(-clearance) if blk.has_point(a) else blk.grow(-0.5)
		if _segment_hits(a, b, r):
			return false
	return true


## Caminho de from até to (inclui to se alcançável; senão termina no ponto livre mais perto).
## Linha livre: [to]. Sem caminho: vazio.
func path(from: Vector2, to: Vector2) -> PackedVector2Array:
	if clear(from, to):
		return PackedVector2Array([to])
	var a := _free_cell(from)
	var b := _free_cell(to)
	if a.x < 0 or b.x < 0:
		return PackedVector2Array()
	var raw := grid.get_point_path(a, b, true)
	if raw.is_empty():
		return raw
	var goal_ok := not _blocked(to) and clear(raw[raw.size() - 1], to)
	if goal_ok:
		raw.append(to)
	# Enxuga: de cada ponto, pula para o mais longe com linha livre.
	var out := PackedVector2Array()
	var cur := from
	var i := 0
	while i < raw.size():
		var j := raw.size() - 1
		while j > i and not clear(cur, raw[j]):
			j -= 1
		cur = raw[j]
		out.append(cur)
		i = j + 1
	return out


## Ponto a até max_px de from, andando pelo caminho até to (from se não há caminho).
func step(from: Vector2, to: Vector2, max_px: float) -> Vector2:
	if max_px <= 0.0:
		return from
	var pts := walk(from, path(from, to), max_px)
	return pts[pts.size() - 1]


## Anda max_px pela lista de pontos a partir de from; devolve os pontos visitados (o último
## é onde parou). Sempre tem pelo menos from.
static func walk(from: Vector2, pts: PackedVector2Array, max_px: float) -> PackedVector2Array:
	var out := PackedVector2Array([from])
	var cur := from
	var left := max_px
	for p in pts:
		var d := cur.distance_to(p)
		if d >= left:
			out.append(cur + (p - cur) * (left / maxf(d, 0.001)))
			return out
		out.append(p)
		left -= d
		cur = p
	return out


## Comprimento do caminho a partir de from.
static func length(from: Vector2, pts: PackedVector2Array) -> float:
	var total := 0.0
	var cur := from
	for p in pts:
		total += cur.distance_to(p)
		cur = p
	return total


## Célula livre mais perto do ponto (anel de até 4 células); (-1, -1) se nenhuma.
func _free_cell(p: Vector2) -> Vector2i:
	var c := Vector2i(((p - area.position) / CELL).floor())
	var best := Vector2i(-1, -1)
	var best_d := INF
	for r in 5:
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var q := c + Vector2i(dx, dy)
				if not grid.is_in_boundsv(q) or grid.is_point_solid(q):
					continue
				var d := grid.get_point_position(q).distance_squared_to(p)
				if d < best_d:
					best = q
					best_d = d
		if best.x >= 0:
			return best
	return best


## Segmento a–b cruza o retângulo (Liang–Barsky).
static func _segment_hits(a: Vector2, b: Vector2, r: Rect2) -> bool:
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return false
	if r.has_point(a) or r.has_point(b):
		return true
	var d := b - a
	var t0 := 0.0
	var t1 := 1.0
	var p := [-d.x, d.x, -d.y, d.y]
	var q := [a.x - r.position.x, r.end.x - a.x, a.y - r.position.y, r.end.y - a.y]
	for k in 4:
		if absf(p[k]) < 1e-6:
			if q[k] < 0.0:
				return false
			continue
		var t: float = q[k] / p[k]
		if p[k] < 0.0:
			t0 = maxf(t0, t)
		else:
			t1 = minf(t1, t)
		if t0 > t1:
			return false
	return true
