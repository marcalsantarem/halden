class_name ForestEvents
extends Node
## Eventos da floresta (T-073; decisões 41/42; roteiro 7.3), ligados por gatilhos nos "marcos"
## do mapa (raio TRIGGER_CELLS, uma vez cada; os feitos vão no save do mapa,
## world.mapas.<id>.eventos):
## - "som_N": sons sem origem: anéis de som saindo de um ponto fora da vista, entre as árvores,
##   sem fonte visível (só o anel; ninguém ouve) + fala "som_mata_N".
## - "deslizamento" (cena sem perigo): fala "deslizamento_antes", tremor de câmera, fade curto e,
##   no escuro, a trilha atrás (marco "deslizamento_soterra") fica soterrada: peças
##   "soterramento"/"soterramento_b" (sólidas) e chão "chao_soterrado"; clareia e fala
##   "deslizamento_depois". Salva em arquivo depois (CONTINUAR já abre soterrado).
## - "estrada_servico": fala "estrada_servico"; "fim" (depois dela): fala "fim_trecho" e a viagem
##   para o "destino" da interação "saida_estrada" (T-086: entrada de Ashford); sem destino (ou
##   "fim"), o fim provisório do PrologueFlow (start_end).
## A sala (`world`, CampaignWorld) dá: player, map, kit, flow, show_line, is_reading,
## apply_map_view, save_game; e chama decorate(map) a cada mapa refeito.

signal fired(id: String)

const TRIGGER_CELLS := 2.0
const SOUND_PREFIX := "som_"
const SOUND_LINE_FMT := "som_mata_%s"
const SLIDE := "deslizamento"
const SLIDE_AREA := "deslizamento_soterra"
const ROAD := "estrada_servico"
const END := "fim"
const END_LINE := "fim_trecho"
const END_INTERACTION := "saida_estrada"

## Som: distância da origem (células), anéis, intervalo e cor.
const SOUND_DIST_CELLS := 11.0
const SOUND_RINGS := 3
const SOUND_RING_GAP_S := 0.3
const SOUND_COLOR := Color(0.85, 0.88, 0.9, 0.75)
## Deslizamento: tremor, fades e peças.
const SHAKE_S := 1.5
const SHAKE_PX := 3.0
const FADE_OUT_S := 0.35
const DARK_S := 0.3
const FADE_IN_S := 0.6
const BURY_MAIN := "soterramento"  # 6 x 6
const BURY_SIDE := "soterramento_b"  # 4 x 4
const BURY_FLOOR := "chao_soterrado"
const BURY_FLOOR_CELLS := 5.0

enum Step { IDLE, SHAKE, FADE_OUT, DARK, FADE_IN }

var world: Node = null
## Ids dos gatilhos já disparados (marcos).
var done: Array[String] = []
var step := Step.IDLE
var t := 0.0
## Anéis do som atual ainda por sair: [origem, raio, atraso].
var pending_rings: Array = []
var last_sound_origin := Vector2.INF
## Mapa que já recebeu o soterramento (evita pôr duas vezes).
var _buried_map: Object = null
var _fade: ColorRect = null


func _init() -> void:
	name = "ForestEvents"


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.name = "SlideFade"
	layer.layer = 19  # abaixo do PrologueFlow (20), acima da GameUi (10)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)
	add_child(layer)


## Gatilhos do mapa: [{"id", "kind", "pos" (mundo), "line"}] na ordem dos marcos.
static func triggers_for(m: WorldMap) -> Array:
	var out: Array = []
	if m == null:
		return out
	for k: String in m.marks:
		var kind := ""
		var line := ""
		if k.begins_with(SOUND_PREFIX) and k.trim_prefix(SOUND_PREFIX).is_valid_int():
			kind = "sound"
			line = SOUND_LINE_FMT % k.trim_prefix(SOUND_PREFIX)
		elif k == SLIDE:
			kind = "slide"
			line = "deslizamento_antes"
		elif k == ROAD:
			kind = "road"
			line = "estrada_servico"
		elif k == END:
			kind = "end"
			line = END_LINE
		if kind != "":
			out.append({"id": k, "kind": kind, "pos": cell_center(m, m.marks[k]), "line": line})
	return out


static func cell_center(m: WorldMap, c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * m.cell


func _process(delta: float) -> void:
	tick(delta)


## Avança o deslizamento/anéis e testa os gatilhos na posição do jogador.
func tick(delta: float) -> void:
	_tick_rings(delta)
	if step != Step.IDLE:
		_tick_slide(delta)
		return
	if world == null or world.player == null or not can_fire():
		return
	var pos: Vector2 = world.player.global_position if world.player.is_inside_tree() else world.player.position
	var tr := trigger_at(pos)
	if not tr.is_empty():
		fire(tr)


## Só dispara com o jogador livre: sem fala, sem fade/abertura do PrologueFlow.
func can_fire() -> bool:
	if world.is_reading():
		return false
	var flow: Variant = world.get(&"flow")
	return flow == null or flow.is_idle()


## Primeiro gatilho não usado no raio de pos ("fim" só depois da estrada).
func trigger_at(pos: Vector2) -> Dictionary:
	var m: WorldMap = world.map
	for tr: Dictionary in triggers_for(m):
		var id := String(tr["id"])
		if done.has(id):
			continue
		if tr["kind"] == "end" and m.marks.has(ROAD) and not done.has(ROAD):
			continue
		if pos.distance_to(tr["pos"]) <= TRIGGER_CELLS * m.cell:
			return tr
	return {}


func fire(tr: Dictionary) -> void:
	var id := String(tr["id"])
	done.append(id)
	match String(tr["kind"]):
		"sound":
			play_sound(world.player.position)
			world.show_line(String(tr["line"]))
		"slide":
			world.show_line(String(tr["line"]))
			_shake()
			_go(Step.SHAKE)
		"road":
			world.show_line(String(tr["line"]))
		"end":
			_mark_used(END_INTERACTION)
			world.show_line(String(tr["line"]))
			var flow: Variant = world.get(&"flow")
			var d: Dictionary = world.interaction_data(END_INTERACTION) if world.has_method(&"interaction_data") else {}
			var dest := String(d.get("destino", ""))
			if flow == null:
				pass
			elif dest != "" and dest != "fim":
				flow.start_travel(dest, String(d.get("entrada", "")))  # T-086: a estrada leva a Ashford
			else:
				flow.start_end()
	fired.emit(id)


func is_busy() -> bool:
	return step != Step.IDLE


## Trava o jogador durante o deslizamento.
func locks_player() -> bool:
	return step != Step.IDLE


# --- Sons sem origem ---

## Anéis a partir de um ponto longe do jogador, entre as árvores (onde há mais peças sólidas).
func play_sound(from: Vector2) -> void:
	var origin := sound_origin(world.map, from)
	last_sound_origin = origin
	var radius: float = SOUND_DIST_CELLS * world.map.cell + 48.0
	for i in SOUND_RINGS:
		pending_rings.append([origin, radius, SOUND_RING_GAP_S * i])
	_tick_rings(0.0)


## Ponto a SOUND_DIST_CELLS do jogador (16 direções), dentro do mundo, com mais árvores perto.
static func sound_origin(m: WorldMap, from: Vector2) -> Vector2:
	var dist := SOUND_DIST_CELLS * m.cell
	var best := Vector2.INF
	var best_score := -1
	for k in 16:
		var c := from + Vector2.from_angle(TAU * k / 16.0) * dist
		if not m.world_rect.grow(-m.cell).has_point(c):
			continue
		var score := 0
		var near := Rect2(c - Vector2(40, 40), Vector2(80, 80))
		for p in m.pieces:
			if p["solid"] and near.intersects(p["box"]):
				score += 1
		if score > best_score:
			best_score = score
			best = c
	return best if best != Vector2.INF else from + Vector2(dist, 0)


func _tick_rings(delta: float) -> void:
	if pending_rings.is_empty():
		return
	var keep: Array = []
	for r: Array in pending_rings:
		r[2] = float(r[2]) - delta
		if float(r[2]) <= 0.0:
			if world is Node and (world as Node).is_inside_tree():
				NoiseEmitter.spawn_ring(world, r[0], r[1], SOUND_COLOR)
		else:
			keep.append(r)
	pending_rings = keep


# --- Deslizamento ---

func _shake() -> void:
	var cam: Variant = world.get(&"iso_cam")
	if cam != null:
		cam.shake(SHAKE_S, SHAKE_PX)


func _go(s: Step) -> void:
	step = s
	t = 0.0


func _tick_slide(delta: float) -> void:
	t += delta
	match step:
		Step.SHAKE:
			if t >= SHAKE_S and not world.is_reading():
				_go(Step.FADE_OUT)
		Step.FADE_OUT:
			if t >= FADE_OUT_S:
				_go(Step.DARK)
				bury()
		Step.DARK:
			if t >= DARK_S:
				_go(Step.FADE_IN)
		Step.FADE_IN:
			if t >= FADE_IN_S:
				_go(Step.IDLE)
				world.show_line("deslizamento_depois")
				if bool(world.get(&"prologue")):
					world.save_game()
	if _fade:
		_fade.color.a = black_alpha()


## Opacidade do preto do deslizamento (0–1).
func black_alpha() -> float:
	match step:
		Step.FADE_OUT:
			return clampf(t / FADE_OUT_S, 0.0, 1.0)
		Step.DARK:
			return 1.0
		Step.FADE_IN:
			return clampf(1.0 - t / FADE_IN_S, 0.0, 1.0)
	return 0.0


func is_buried() -> bool:
	return _buried_map != null and _buried_map == world.map


## Soterra a trilha no mapa atual e refaz colisão, navegação e desenho.
func bury() -> void:
	if decorate(world.map):
		world.apply_map_view()
	_unstick_player()


## Mapa (re)montado: põe o soterramento se o deslizamento já aconteceu. Retorna se mudou.
func decorate(m: WorldMap) -> bool:
	if m == null or m == _buried_map or not done.has(SLIDE) \
			or step == Step.SHAKE or step == Step.FADE_OUT:
		return false
	if not add_burial(m, world.kit):
		return false
	_buried_map = m
	return true


## Peças do soterramento no marco "deslizamento_soterra": a grande no meio da trilha e uma
## faixa de menores na perpendicular à trilha (do marco "deslizamento" até ele) de borda a borda
## do mundo, encostadas (a mata não é fechada: sem a faixa, dava para contornar); chão soterrado
## em volta da trilha; objetos que ficariam por baixo saem.
static func add_burial(m: WorldMap, kit: IsoKit) -> bool:
	if not m.marks.has(SLIDE_AREA) or kit == null:
		return false
	var c: Vector2i = m.marks[SLIDE_AREA]
	var dir := Vector2(1, 1)
	if m.marks.has(SLIDE):
		var d := Vector2(c - (m.marks[SLIDE] as Vector2i))
		if d.length() > 0.0:
			dir = d
	var placed: Array = [[BURY_MAIN, c - Vector2i(3, 3), Vector2i(6, 6)]]
	var step := side_step(dir)
	var cells := Rect2(Vector2.ZERO, m.world_rect.size / m.cell)
	for s in [-1, 1]:
		var k := 1
		while true:
			var o: Vector2i = c + step * k * s - Vector2i(2, 2)
			if not cells.intersects(Rect2(Vector2(o), Vector2(4, 4))):
				break
			placed.append([BURY_SIDE, o, Vector2i(4, 4)])
			k += 1
	var areas: Array[Rect2] = []
	for p: Array in placed:
		areas.append(Rect2(Vector2(p[1]) * m.cell, Vector2(p[2]) * m.cell))
	var kept: Array = []
	for p in m.pieces:
		var hit := false
		for a in areas:
			if a.has_point(p["pos"] + Vector2(0.5, 0.5)):
				hit = true
				break
		if not hit:
			kept.append(p)
	m.pieces = kept
	for p: Array in placed:
		if kit.has(String(p[0])):
			m._add_piece(kit, String(p[0]), p[1], "")
	if kit.has(BURY_FLOOR):
		var center := Vector2(c) + Vector2(0.5, 0.5)
		for f in m.floor_cells:
			var fc: Vector2 = f["pos"] / m.cell + Vector2(0.5, 0.5)
			if fc.distance_to(center) <= BURY_FLOOR_CELLS:
				f["peca"] = BURY_FLOOR
	return true


## Passo da faixa: perpendicular à trilha, em diagonal (3 células, peças 4 x 4 encostadas) ou
## reto (4 células).
static func side_step(dir: Vector2) -> Vector2i:
	var side := Vector2(dir.y, -dir.x).normalized()
	var sx := signi(roundi(side.x * 2.0))
	var sy := signi(roundi(side.y * 2.0))
	if sx != 0 and sy != 0:
		return Vector2i(sx, sy) * 3
	return Vector2i(sx, sy) * 4


## Áreas sólidas do soterramento (mundo), para testes e para tirar o jogador de dentro.
static func burial_rects(m: WorldMap) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for p in m.pieces:
		var n := String(p["peca"])
		if n == BURY_MAIN or n == BURY_SIDE:
			out.append(p["box"])
	return out


## Se o soterramento caiu em cima do jogador, ele volta para o marco do deslizamento.
func _unstick_player() -> void:
	var m: WorldMap = world.map
	var p: Node2D = world.player
	if p == null or not m.marks.has(SLIDE):
		return
	for r in burial_rects(m):
		if r.grow(8.0).has_point(p.position):
			p.position = cell_center(m, m.marks[SLIDE])
			return


## A interação equivalente vira usada (o USAR não repete).
func _mark_used(id: String) -> void:
	if world.has_method(&"interactable_list"):
		for it in world.interactable_list():
			if String(it.id) == id:
				it.used = true


# --- Save ---

func state() -> Array:
	return done.duplicate()


func apply_state(ids: Array) -> void:
	done.clear()
	for v in ids:
		done.append(String(v))
	_go(Step.IDLE)
	pending_rings.clear()
	if _fade:
		_fade.color.a = 0.0
	if decorate(world.map):
		world.apply_map_view()
