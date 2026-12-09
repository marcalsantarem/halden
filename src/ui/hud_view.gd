extends Control
## HUD (GDD 8.5): vida com coração, 4 tracinhos de fôlego, revólver com tambor e reserva,
## lanterna; aviso de vida baixa. No turno: faixa da rodada, aviso de início, mensagem
## num lugar fixo e dicas de teclado (PC).

const TEXT := Color(0.92, 0.9, 0.82)
const DIM := Color(0.55, 0.55, 0.58)
const HP_COLOR := Color(0.78, 0.16, 0.14)
const HP_BACK := Color(0.12, 0.1, 0.1, 0.85)
const STAMINA := Color(0.88, 0.88, 0.82)
const TIRED := Color(0.9, 0.5, 0.28)
const PANEL := Color(0, 0, 0, 0.45)
const LOW_HP := 35
const HP_BAR_W := 40
const MSG_Y := 23.0
const START_Y := 40.0

const HEART := ".#.#. ##### ##### .###. ..#.."
const GUN := "######## ######## .##.... .#....."

var ui: GameUi
var _t := 0.0


func _ready() -> void:
	ui = get_parent() as GameUi
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_t += delta


func _draw() -> void:
	if ui == null or not ui.is_bound():
		return
	var size_v := get_viewport_rect().size
	var p: Player = ui.player
	var low := p.hp > 0 and p.hp < LOW_HP
	if low:
		_draw_low_hp_vignette(size_v)
	_draw_health(p, low)
	_draw_ammo(p, size_v)
	if ui.in_turn():
		_draw_turn(p, size_v)
	_draw_message(size_v)
	if p.hp <= 0:
		_draw_dead(size_v)
	elif not ui.touch_mode:
		_draw_pc_hints(size_v)
	elif not ui.in_turn() and ui.hint_t > 0.0:
		_draw_hint_line(size_v, UiText.t("hud.hint_touch"), minf(1.0, ui.hint_t))


# --- Canto esquerdo: vida e fôlego ---

func _draw_health(p: Player, low: bool) -> void:
	var o := Vector2(4 + ui.safe.x, 4 + ui.safe.y)
	var beat := low and fmod(_t, 0.8) < 0.25
	_draw_bits(o + Vector2(0, 0), HEART, 5, HP_COLOR.lightened(0.35) if beat else HP_COLOR)
	var bar := Rect2(o + Vector2(8, 1), Vector2(HP_BAR_W, 3))
	draw_rect(bar.grow(1), HP_BACK)
	var frac := clampf(float(p.hp) / maxf(1.0, p.max_hp), 0.0, 1.0)
	draw_rect(Rect2(bar.position, Vector2(roundf(bar.size.x * frac), bar.size.y)), HP_COLOR.lightened(0.2) if beat else HP_COLOR)
	# Fôlego: 4 tracinhos (GDD 4.1).
	for i in 4:
		var r := Rect2(o + Vector2(8 + i * 10, 7), Vector2(9, 2))
		draw_rect(r.grow(0.5), HP_BACK)
		var fill := clampf(p.stamina - i, 0.0, 1.0)
		if fill > 0.0:
			draw_rect(Rect2(r.position, Vector2(roundf(r.size.x * fill), r.size.y)), TIRED if p.tired else STAMINA)
	var y := o.y + 11
	if low:
		PixelFont.draw(self, Vector2(o.x, y), UiText.t("hud.low_hp"), HP_COLOR.lightened(0.3) if beat else HP_COLOR.lightened(0.15))
		y += PixelFont.LINE_H
	if p.tired:
		PixelFont.draw(self, Vector2(o.x, y), UiText.t("hud.tired"), TIRED)


func _draw_low_hp_vignette(size_v: Vector2) -> void:
	var a := 0.18 + 0.12 * sin(_t * TAU / 0.8)
	for i in 6:
		var c := Color(0.35, 0.0, 0.0, a * (1.0 - i / 6.0))
		draw_rect(Rect2(i, i, size_v.x - i * 2, size_v.y - i * 2), c, false, 1.0)


# --- Canto direito: arma, tambor, reserva, lanterna ---

func _draw_ammo(p: Player, size_v: Vector2) -> void:
	var right := size_v.x - 4 - ui.safe.z
	var top := 4 + ui.safe.y
	# Tambor: 6 câmaras em círculo, cheias acesas.
	var c := Vector2(right - 6, top + 6)
	draw_circle(c, 6.5, Color(0, 0, 0, 0.5))
	var cap: int = maxi(1, p.mag_capacity)
	for i in cap:
		var a := -PI / 2.0 + TAU * i / cap
		var q := (c + Vector2.from_angle(a) * 4.0).floor()
		var full := i < p.mag
		draw_rect(Rect2(q - Vector2(1, 1), Vector2(2, 2)), Color(0.95, 0.82, 0.45) if full else Color(0.28, 0.28, 0.3))
	draw_rect(Rect2(c.floor(), Vector2.ONE), Color(0.2, 0.2, 0.22))
	var dry := p.mag <= 0
	# Revólver e reserva.
	var res := "+%d" % p.reserve
	var rw := PixelFont.measure(res)
	PixelFont.draw(self, Vector2(right - 14 - rw, top + 2), res, HP_COLOR.lightened(0.3) if dry else TEXT)
	_draw_bits(Vector2(right - 14 - rw - 11, top + 3), GUN, 8, Color(0.7, 0.7, 0.74))
	# Lanterna.
	var ly := top + 15
	var on := p.flashlight_on
	var lx := right - 12
	draw_rect(Rect2(lx, ly + 1, 5, 3), Color(0.6, 0.6, 0.64) if on else DIM.darkened(0.3))
	draw_rect(Rect2(lx + 5, ly, 2, 5), Color(0.75, 0.75, 0.8) if on else DIM.darkened(0.3))
	if on:
		draw_colored_polygon(PackedVector2Array([Vector2(lx + 7, ly), Vector2(lx + 12, ly - 2), Vector2(lx + 12, ly + 7), Vector2(lx + 7, ly + 5)]), Color(1, 0.92, 0.6, 0.7))
	else:
		draw_line(Vector2(lx - 1, ly + 6), Vector2(lx + 9, ly - 1), HP_COLOR.lightened(0.2), 1.0)


# --- Turno ---

func _draw_turn(p: Player, size_v: Vector2) -> void:
	var cx := size_v.x / 2.0
	var mine := ui.turn.whose == &"player"
	var banner := CombatUiLogic.turn_banner(ui.turn.round_num, ui.turn.whose)
	var w := PixelFont.measure(banner)
	draw_rect(Rect2(cx - w / 2.0 - 4, 2 + ui.safe.y, w + 8, 10), PANEL)
	PixelFont.draw_centered(self, cx, 2 + ui.safe.y + 1, banner, TEXT if mine else CombatUiLogic.BAD_COLOR)
	var chips: PackedStringArray = []
	var chip_cols: Array = []
	if is_instance_valid(p.grabbed_by):
		chips.append(UiText.t("turn.grabbed"))
		chip_cols.append(CombatUiLogic.BAD_COLOR)
	if p.aimed:
		chips.append(UiText.t("turn.aimed"))
		chip_cols.append(CombatUiLogic.TIER_COLORS[&"firm"])
	if not chips.is_empty():
		var total := 0
		for s in chips:
			total += PixelFont.measure(s) + 8
		var x := cx - total / 2.0 + 4
		for i in chips.size():
			PixelFont.draw(self, Vector2(x, 12 + ui.safe.y), chips[i], chip_cols[i])
			x += PixelFont.measure(chips[i]) + 8
	if ui.start_t > 0.0 and ui.start_kind != &"":
		var a := clampf(ui.start_t / 0.4, 0.0, 1.0)
		var col: Color = CombatUiLogic.start_color(ui.start_kind)
		var title := CombatUiLogic.start_title(ui.start_kind)
		var sub := CombatUiLogic.start_sub(ui.start_kind)
		var tw := PixelFont.measure(title, 2)
		draw_rect(Rect2(cx - tw / 2.0 - 6, START_Y - 3, tw + 12, 30), Color(0, 0, 0, 0.55 * a))
		PixelFont.draw_centered(self, cx, START_Y - 2, title, Color(col, a), 2)
		PixelFont.draw_centered(self, cx, START_Y + 15, sub, Color(TEXT, a))


## Lugar fixo das mensagens (uma por vez, fila em MessageQueue).
func _draw_message(size_v: Vector2) -> void:
	var text := ui.messages.visible_text()
	if text.is_empty():
		return
	var a := ui.messages.alpha()
	var col: Color = ui.messages.current.get("color", TEXT)
	var w := PixelFont.measure(text)
	var y := MSG_Y + ui.safe.y
	draw_rect(Rect2(size_v.x / 2.0 - w / 2.0 - 3, y, w + 6, 9), Color(0, 0, 0, 0.5 * a))
	PixelFont.draw_centered(self, size_v.x / 2.0, y, text, Color(col, a))


func _draw_dead(size_v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, size_v), Color(0.1, 0, 0, 0.45))
	var cy := size_v.y / 2.0 - 12
	PixelFont.draw_centered(self, size_v.x / 2.0, cy, UiText.t("hud.dead"), CombatUiLogic.BAD_COLOR, 2)
	var hint := UiText.t("hud.restart_touch") if ui.touch_mode else UiText.t("hud.restart_pc")
	PixelFont.draw_centered(self, size_v.x / 2.0, cy + 18, hint, TEXT)


func _draw_pc_hints(size_v: Vector2) -> void:
	if ui.in_turn():
		var lines: PackedStringArray
		if ui.ghost_active:
			lines = [UiText.t("hint.ghost_pc")]
		else:
			lines = CombatUiLogic.wrap_tokens(CombatUiLogic.pc_hint_tokens(ui.actions()), int(size_v.x) - 8)
		var y := size_v.y - 3 - lines.size() * PixelFont.LINE_H
		for line in lines:
			PixelFont.draw_centered(self, size_v.x / 2.0, y, line, Color(TEXT, 0.8))
			y += PixelFont.LINE_H
	elif ui.hint_t > 0.0:
		_draw_hint_line(size_v, UiText.t("hud.hint_pc"), minf(1.0, ui.hint_t))


func _draw_hint_line(size_v: Vector2, text: String, a: float) -> void:
	var lines := CombatUiLogic.wrap_tokens(text.split(" · "), int(size_v.x) - 8)
	var y := size_v.y - 3 - lines.size() * PixelFont.LINE_H - ui.safe.w
	for line in lines:
		PixelFont.draw_centered(self, size_v.x / 2.0, y, line, Color(TEXT, 0.75 * a))
		y += PixelFont.LINE_H


func _draw_bits(pos: Vector2, rows: String, w: int, col: Color) -> void:
	var bits := rows.replace(" ", "")
	var h := bits.length() / w
	for y in h:
		for x in w:
			if bits[y * w + x] == "#":
				draw_rect(Rect2(pos.floor() + Vector2(x, y), Vector2.ONE), col)
