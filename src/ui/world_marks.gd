extends Node2D
## Marcas do turno sobre o cenário, desenhadas na tela (acima da luz): anéis Perto/Médio/Longe,
## mira na cor do acerto, ícone de intenção (só iluminado), fantasma do recuar e aviso de
## infectado fora da tela.

const RING_COLOR := Color(1, 1, 1, 0.14)
const RING_LABEL := Color(1, 1, 1, 0.38)
const GHOST_COLOR := Color(0.62, 0.78, 1.0, 0.85)
const EDGE_COLOR := Color(1.0, 0.3, 0.25)
const ALERT_EDGE_PX := 360.0  # alertas fora da luta até essa distância aparecem na borda

## Ícones 5×5 da intenção (linhas separadas por espaço).
const INTENT_ICONS := {
	&"advance": "..#.. ...#. ##### ...#. ..#..",
	&"attack": "#.#.# #.#.# #.#.# .###. ..#..",
	&"grab": ".#.#. ##### ##### .###. .###.",
	&"hesitate": ".###. #...# ..##. ..... ..#..",
	&"scream": "#.#.# .#.#. #.#.# .#.#. #.#.#",
	&"leap_back": "..#.. .#... ##### .#... ..#..",
	&"idle": "##### ...#. ..#.. .#... #####",
	&"sit": "##### ...#. ..#.. .#... #####",
}
const INTENT_COLORS := {
	&"advance": Color(1.0, 0.75, 0.35), &"attack": Color(1.0, 0.3, 0.25), &"grab": Color(1.0, 0.3, 0.25),
	&"scream": Color(1.0, 0.55, 0.2), &"leap_back": Color(0.8, 0.8, 0.85), &"hesitate": Color(0.8, 0.8, 0.85),
	&"idle": Color(0.6, 0.6, 0.65), &"sit": Color(0.6, 0.6, 0.65),
}

var ui: GameUi
var _blink := 0.0


func _ready() -> void:
	ui = get_parent() as GameUi


func _process(delta: float) -> void:
	_blink = fmod(_blink + delta, 1.0)


func _draw() -> void:
	if ui == null or not ui.is_bound() or not ui.in_turn():
		return
	var p: Player = ui.player
	var o := ui.world_to_screen(p.global_position)
	_draw_rings(o)
	var t := ui.valid_target()
	for e in ui.turn.participants:
		if not is_instance_valid(e):
			continue
		var s := ui.world_to_screen(e.global_position)
		var icon := ui.intent_of(e)
		if icon != &"" and INTENT_ICONS.has(icon):
			_draw_icon(s + Vector2(-2, -17), INTENT_ICONS[icon], INTENT_COLORS.get(icon, Color.WHITE))
	if is_instance_valid(ui.hover) and ui.hover != t:
		draw_arc(ui.world_to_screen(ui.hover.global_position), 8.0, 0.0, TAU, 16, Color(1, 1, 1, 0.5), 1.0)
	if t:
		_draw_reticle(o, ui.world_to_screen(t.global_position), ui.turn.hit_tier_for(t), p.aimed)
	if ui.ghost_active:
		_draw_ghost(p)
	_draw_edge_marks()


func _draw_rings(o: Vector2) -> void:
	var names := ["turn.band.near", "turn.band.mid", "turn.band.far"]
	var radii := [CombatRules.NEAR_PX, CombatRules.MID_PX, CombatRules.FAR_PX]
	var view := get_viewport_rect()
	for i in 3:
		var r: float = radii[i]
		draw_arc(o, r, 0.0, TAU, 24 + i * 24, RING_COLOR, 1.0)
		var lp := o + Vector2(r, 0).rotated(-0.35) + Vector2(2, -6)
		var txt := UiText.t(names[i])
		if view.grow(-2).has_point(lp) and view.has_point(lp + Vector2(PixelFont.measure(txt), 6)):
			PixelFont.draw(self, lp, txt, RING_LABEL, 1, false)


## Colchetes em volta do alvo e traço do jogador até ele, na cor do acerto (sem número).
func _draw_reticle(o: Vector2, s: Vector2, tier: StringName, aimed: bool) -> void:
	var col := CombatUiLogic.tier_color(tier)
	var k := 6.0 if aimed else 9.0
	var arm := 3.0
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var c := s + Vector2(sx * k, sy * k)
			draw_line(c, c - Vector2(sx * arm, 0), col, 1.0)
			draw_line(c, c - Vector2(0, sy * arm), col, 1.0)
	draw_rect(Rect2(s.floor(), Vector2.ONE), col)
	var d := s - o
	if d.length() > 16.0:
		var dir := d.normalized()
		draw_line(o + dir * 8.0, o + dir * 14.0, col, 1.0)
	var word := UiText.t("turn.tier.%s" % tier)
	PixelFont.draw_centered(self, s.x, s.y + k + 1, word, col)


func _draw_ghost(p: Player) -> void:
	var from := p.global_position
	var dest: Vector2 = ui.room.move_actor(p, from + ui.ghost_offset.limit_length(ui.retreat_px()))
	var o := ui.world_to_screen(from)
	var g := ui.world_to_screen(dest)
	draw_arc(o, ui.retreat_px(), 0.0, TAU, 32, Color(GHOST_COLOR, 0.18), 1.0)
	var n := int(o.distance_to(g) / 4.0)
	for i in n:
		if i % 2 == 0:
			draw_line(o.lerp(g, float(i) / n), o.lerp(g, float(i + 1) / n), Color(GHOST_COLOR, 0.6), 1.0)
	draw_arc(g, 5.0, 0.0, TAU, 12, GHOST_COLOR, 1.0)
	draw_circle(g, 2.0, Color(GHOST_COLOR, 0.5))


## Triângulo na borda para infectados da luta (ou alertas chegando) fora da tela.
func _draw_edge_marks() -> void:
	var view := get_viewport_rect()
	var p: Player = ui.player
	var on := ui.reinforce_t <= 0.0 or _blink < 0.6
	for e in ui.room.infected_list():
		if not is_instance_valid(e):
			continue
		var joined: bool = ui.turn.is_participant(e)
		var coming: bool = not joined and e.is_alert() and not e.lost_track \
			and p.global_position.distance_to(e.global_position) <= ALERT_EDGE_PX
		if not joined and not coming:
			continue
		var s := ui.world_to_screen(e.global_position)
		if view.grow(-4).has_point(s):
			continue
		var at := CombatUiLogic.edge_point(view, s, 10.0)
		var dir := (s - at).normalized()
		var col := Color(EDGE_COLOR, 1.0 if on else 0.35) if coming or ui.reinforce_t > 0.0 else Color(EDGE_COLOR, 0.7)
		var side := Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([at + dir * 6.0, at - dir * 2.0 + side * 4.0, at - dir * 2.0 - side * 4.0]), col)


func _draw_icon(pos: Vector2, rows: String, col: Color) -> void:
	var bits := rows.replace(" ", "")
	var at := pos.floor()
	draw_rect(Rect2(at - Vector2(1, 1), Vector2(7, 7)), Color(0, 0, 0, 0.6))
	for y in 5:
		for x in 5:
			if bits[y * 5 + x] == "#":
				draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), col)
