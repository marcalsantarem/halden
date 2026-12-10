extends Node2D
## Marcas do turno sobre o cenário, desenhadas na tela (acima da luz): anéis Perto/Médio/Longe,
## mira na cor do acerto, ícone de intenção (só iluminado), fantasma do recuar e aviso de
## infectado fora da tela. No simples (T-033): sem anéis nem fantasma; HP em gomos sobre cada
## infectado (também no escuro), intenção com 1 palavra, alvo com contorno e seta, números subindo.

const RING_COLOR := Color(1, 1, 1, 0.14)
const RING_LABEL := Color(1, 1, 1, 0.38)
const GHOST_COLOR := Color(0.62, 0.78, 1.0, 0.85)
const EDGE_COLOR := Color(1.0, 0.3, 0.25)
const RING_LABEL_ISO_ANGLE := -1.2  # no iso: ângulo no mundo que cai à direita, acima, na tela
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
	if ui == null or not ui.is_bound():
		return
	_draw_popups()
	if not ui.in_turn():
		return
	if ui.is_simple():
		_draw_simple()
		return
	var p: Player = ui.player
	var o := ui.world_to_screen(p.global_position)
	_draw_rings(o, p.global_position)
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


# --- Simples ---

func _draw_simple() -> void:
	var p: Player = ui.player
	var o := ui.world_to_screen(p.global_position)
	var t := ui.valid_target()
	var acting = ui.acting_now()
	for e in ui.turn.participants:
		if not is_instance_valid(e):
			continue
		var s := ui.world_to_screen(e.global_position)
		var pips := SimpleCombat.hp_pips(e.hp, e.max_hp)
		var flash := ui.pip_flash.has(e) and fmod(ui.pip_flash[e], 0.25) > 0.125
		_draw_pips(s + Vector2(0, -21), pips, flash)
		var w := ui.intent_word_of(e)
		if not w.is_empty():
			var col: Color = w.color
			if e == acting and _blink > 0.5:
				col = col.lightened(0.5)
			var tw := PixelFont.measure(w.text)
			draw_rect(Rect2(s.x - tw / 2.0 - 1, s.y - 31, tw + 2, 7), Color(0, 0, 0, 0.55))
			PixelFont.draw_centered(self, s.x, s.y - 32, w.text, col)
	if is_instance_valid(ui.hover) and ui.hover != t:
		draw_arc(ui.world_to_screen(ui.hover.global_position), 8.0, 0.0, TAU, 16, Color(1, 1, 1, 0.5), 1.0)
	if t:
		var s := ui.world_to_screen(t.global_position)
		_draw_reticle_simple(o, s, ui.turn.hit_tier_for(t))
	_draw_edge_marks()


## Barra em gomos de 10 HP centrada em c (colapsado: barra fina).
func _draw_pips(c: Vector2, pips: Vector2i, flash: bool) -> void:
	var thin := pips.y > 5
	var pw := 2.0 if thin else 4.0
	var ph := 2.0 if thin else 3.0
	var gap := 1.0
	var w := pips.y * pw + (pips.y - 1) * gap
	var x0 := floorf(c.x - w / 2.0)
	draw_rect(Rect2(x0 - 1, c.y - 1, w + 2, ph + 2), Color(0, 0, 0, 0.75))
	for i in pips.y:
		var full := i < pips.x
		var last_lost := i == pips.x  # o gomo que acabou de cair
		var col := Color(0.9, 0.2, 0.16) if full else Color(0.25, 0.22, 0.22)
		if flash and last_lost:
			col = Color(1, 1, 1)
		draw_rect(Rect2(x0 + i * (pw + gap), c.y, pw, ph), col)


## Contorno branco piscante e seta acima do alvo; colchetes na cor do acerto (sem palavra).
func _draw_reticle_simple(o: Vector2, s: Vector2, tier: StringName) -> void:
	var col := CombatUiLogic.tier_color(tier)
	var on := _blink < 0.6
	if on:
		draw_arc(s, 9.0, 0.0, TAU, 20, Color(1, 1, 1, 0.9), 1.0)
	var k := 11.0
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var c := s + Vector2(sx * k, sy * k)
			draw_line(c, c - Vector2(sx * 3.0, 0), col, 1.0)
			draw_line(c, c - Vector2(0, sy * 3.0), col, 1.0)
	var ay := s.y - 38.0
	draw_colored_polygon(PackedVector2Array([Vector2(s.x - 3, ay), Vector2(s.x + 3, ay), Vector2(s.x, ay + 3)]), Color(1, 1, 1, 0.95))
	var d := s - o
	if d.length() > 16.0:
		var dir := d.normalized()
		draw_line(o + dir * 8.0, o + dir * 14.0, col, 1.0)


## Números de dano subindo (e "ERROU").
func _draw_popups() -> void:
	for pop in ui.popups:
		var n = pop.node
		var at: Vector2 = n.global_position if is_instance_valid(n) else pop.pos
		var k: float = 1.0 - pop.t / GameUi.POPUP_S
		var side := int(pop.get("side", 1))
		var slot := int(pop.get("slot", 0))
		var s := ui.world_to_screen(at) + Vector2(16 * side, -12 - 9 * slot - 10.0 * k)
		var a := clampf(pop.t / 0.3, 0.0, 1.0)
		PixelFont.draw_centered(self, s.x, s.y, pop.text, Color(pop.color, a))


func _draw_rings(o: Vector2, center: Vector2) -> void:
	var names := ["turn.band.near", "turn.band.mid", "turn.band.far"]
	var radii := [CombatRules.NEAR_PX, CombatRules.MID_PX, CombatRules.FAR_PX]
	var view := get_viewport_rect()
	for i in 3:
		var r: float = radii[i]
		var lp := o + Vector2(r, 0).rotated(-0.35) + Vector2(2, -6)
		if _projected():
			# Sala iso (T-048): o anel do mundo projetado vira elipse; rótulo na borda dela.
			_draw_ring_projected(center, r, 24 + i * 24, RING_COLOR)
			lp = ui.world_to_screen(center + Vector2.from_angle(RING_LABEL_ISO_ANGLE) * r) + Vector2(2, -6)
		else:
			draw_arc(o, r, 0.0, TAU, 24 + i * 24, RING_COLOR, 1.0)
		var txt := UiText.t(names[i])
		if ring_label_fits(view, Rect2(lp, Vector2(PixelFont.measure(txt), 6)), ui.safe):
			PixelFont.draw(self, lp, txt, RING_LABEL, 1, false)


## Rótulo do anel só dentro da tela e longe do HUD de cima à direita (arma, lanterna, MENU; H9).
static func ring_label_fits(view: Rect2, label: Rect2, safe := Vector4.ZERO) -> bool:
	if not view.grow(-2).encloses(label):
		return false
	var menu := SimpleCombat.menu_button_rect(view.size, safe)
	var hud_corner := Rect2(menu.position.x, view.position.y, view.end.x - menu.position.x, menu.end.y - view.position.y)
	return not label.intersects(hud_corner.grow(3))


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
	if _projected():
		_draw_ring_projected(from, ui.retreat_px(), 32, Color(GHOST_COLOR, 0.18))
	else:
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


## Sala que projeta os anéis (iso, T-048): tem ring_points (círculo do mundo em pontos).
func _projected() -> bool:
	return ui.room.has_method(&"ring_points")


## Anel de raio r do mundo em volta de center, cada ponto levado à tela (elipse no iso).
func _draw_ring_projected(center: Vector2, r: float, segments: int, col: Color) -> void:
	var pts := PackedVector2Array()
	for w: Vector2 in ui.room.ring_points(center, r, segments):
		pts.append(ui.world_to_screen(w))
	draw_polyline(pts, col, 1.0)


func _draw_icon(pos: Vector2, rows: String, col: Color) -> void:
	var bits := rows.replace(" ", "")
	var at := pos.floor()
	draw_rect(Rect2(at - Vector2(1, 1), Vector2(7, 7)), Color(0, 0, 0, 0.6))
	for y in 5:
		for x in 5:
			if bits[y * 5 + x] == "#":
				draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), col)
