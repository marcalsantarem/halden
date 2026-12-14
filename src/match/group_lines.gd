class_name GroupLines
extends Node
## T-100: falas do Jonah no primeiro grupo de infectados (marco "grupo" do mapa; ruas.json).
## Chegando a SEE_CELLS do marco, com linha de visão, e alguém do grupo vivo: "infectados_grupo_ver".
## T-107 (K1 do qa-M6): também a WATCH_PX de um do grupo, com linha de visão até ele. WATCH_PX é
## o maior alcance da visão em cone (Perception.SIGHT_PX: em pé, com luz) + WARN_PX: a fala sai
## antes de qualquer um do grupo poder ver o jogador (agachado ou não, de qualquer lado).
## Depois, com o grupo derrotado (todos mortos) ou contornado (o jogador passou PASS_CELLS além
## do marco, na direção em que chegou, sem ninguém do grupo alerta): "infectados_grupo_depois".
## Uma vez cada; estado no save do mapa (world.mapas.<id>.grupo: {"ver", "depois", "de": [x, y]}).
## Grupo: inimigos do mapa (não feridos) a até MEMBER_CELLS do marco.
##
## world: CampaignWorld (ou dublê) com player, turn, show_line(key), is_reading(), has_los(a, b)
## e infected_list().

const MARK := "grupo"
const LINE_SEE := "infectados_grupo_ver"
const LINE_AFTER := "infectados_grupo_depois"
const SEE_CELLS := 7.0
const MEMBER_CELLS := 6.0
const PASS_CELLS := 6.0
## T-107: folga antes do alcance da visão (2 células).
const WARN_PX := 32.0
const WATCH_PX := Perception.SIGHT_PX + WARN_PX

var world: Node = null
var cell := 16.0
var point := Vector2.ZERO
## Ids dos infectados do grupo.
var members: Array[String] = []
var seen := false
var after := false
## Onde o jogador estava ao ver o grupo (direção de chegada, para o "contornou").
var approach := Vector2.INF


## Monta a partir do marco e da lista "inimigos" do mapa. Nulo se o mapa não tem o marco.
static func from_map(m: WorldMap, enemies: Array) -> GroupLines:
	if m == null or not m.marks.has(MARK):
		return null
	var g := GroupLines.new()
	g.cell = m.cell
	var c: Vector2i = m.marks[MARK]
	g.point = CampaignEnemies.cell_point([c.x, c.y], m.cell)
	g.members = members_near(g.point, enemies, m.cell)
	return g


## Ids dos inimigos (não feridos) a até MEMBER_CELLS do ponto.
static func members_near(p: Vector2, enemies: Array, cell_px: float) -> Array[String]:
	var out: Array[String] = []
	for d in enemies:
		if not (d is Dictionary) or String(d.get("tipo", "")) == "ferido":
			continue
		if CampaignEnemies.cell_point(d.get("celula"), cell_px).distance_to(p) <= MEMBER_CELLS * cell_px:
			out.append(String(d.get("id", "")))
	return out


## Infectados do grupo ainda de pé.
func alive() -> Array:
	return world.infected_list().filter(func(e): return is_instance_valid(e) and e.hp > 0 \
		and members.has(String(e.name)))


## Por quadro (CampaignWorld._process). Retorna a fala que tocou ("" se nenhuma).
func tick() -> String:
	if world == null or world.player == null or world.player.hp <= 0 or (seen and after):
		return ""
	if world.turn.active or world.is_reading():
		return ""
	var p: Vector2 = world.player.global_position
	if not seen:
		if not sees_group(p):
			return ""
		seen = true
		approach = p
		world.show_line(LINE_SEE)
		return LINE_SEE
	if not done(p):
		return ""
	after = true
	world.show_line(LINE_AFTER)
	return LINE_AFTER


## Avista o grupo (alguém dele vivo): perto do marco com linha de visão até ele, ou a WATCH_PX
## de um do grupo com linha de visão até esse (T-107).
func sees_group(p: Vector2) -> bool:
	var left := alive()
	if left.is_empty():
		return false
	if p.distance_to(point) <= SEE_CELLS * cell and world.has_los(p, point):
		return true
	for e in left:
		var q: Vector2 = e.global_position if e.is_inside_tree() else e.position
		if p.distance_to(q) <= WATCH_PX and world.has_los(p, q):
			return true
	return false


## Grupo derrotado, ou contornado (passou do marco e ninguém do grupo alerta).
func done(p: Vector2) -> bool:
	var left := alive()
	if left.is_empty():
		return true
	for e in left:
		if e.is_alert():
			return false
	return passed(p)


## O jogador está PASS_CELLS além do marco, na direção em que chegou.
func passed(p: Vector2) -> bool:
	if approach == Vector2.INF or approach.is_equal_approx(point):
		return false
	var dir := (point - approach).normalized()
	return (p - point).dot(dir) >= PASS_CELLS * cell


func state() -> Dictionary:
	var s := {"ver": seen, "depois": after}
	if approach != Vector2.INF:
		s["de"] = SaveState.vec(approach)
	return s


func apply_state(s: Variant) -> void:
	var d: Dictionary = s if s is Dictionary else {}
	seen = bool(d.get("ver", false))
	after = bool(d.get("depois", false))
	approach = SaveState.to_vec(d["de"]) if d.has("de") else Vector2.INF
