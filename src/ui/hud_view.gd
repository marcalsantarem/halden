extends Control
## HUD (GDD 8.5): vida com coração, pistola com pente e reserva,
## lanterna; aviso de vida baixa. No turno: faixa da rodada, aviso de início, mensagem
## num lugar fixo e dicas de teclado (PC). Simples (T-033): bordas escuras, banners COMBATE!/
## EMBOSCADA!/saída, fila de retratos, linha de resultado e o botão REINICIAR.
## T-026: arma em mãos (munição só na pistola; sem arma, SEM ARMA e nada de munição — T-044), curativos e kits, números de cura, escolhedor de
## item no PC e tela de morte com CONTINUAR/RECOMEÇAR.

const TEXT := Color(0.92, 0.9, 0.82)
const DIM := Color(0.55, 0.55, 0.58)
const HP_COLOR := Color(0.78, 0.16, 0.14)
const HP_BACK := Color(0.12, 0.1, 0.1, 0.85)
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
	var simple := ui.is_simple()
	if simple and ui.in_turn():
		_draw_edge_dark(size_v)
	_draw_health(p, low)
	_draw_ammo(p, size_v)
	if ui.in_turn() and p.hp > 0:
		if simple:
			_draw_turn_simple(p, size_v)
		else:
			_draw_turn(p, size_v)
	if simple:
		_draw_result(size_v)
		_draw_exit_banner(size_v)
	_draw_message(size_v)
	if p.hp > 0:
		_draw_menu_button(size_v)
		if not ui.touch_mode:
			_draw_item_choice()
	if p.hp <= 0:
		_draw_dead(size_v)
	elif ui.is_reading():
		pass  # I4 (T-080): a dica não cobre o rodapé do documento/diálogo
	elif not ui.touch_mode:
		_draw_pc_hints(size_v)
	elif not ui.in_turn() and ui.hint_t > 0.0:
		_draw_hint_line(size_v, " · ".join(explore_hint_tokens(ui, true)), minf(1.0, ui.hint_t))


# --- Canto esquerdo: vida ---

func _draw_health(p: Player, low: bool) -> void:
	var o := Vector2(4 + ui.safe.x, 4 + ui.safe.y)
	var beat := low and fmod(_t, 0.8) < 0.25
	_draw_bits(o + Vector2(0, 0), HEART, 5, HP_COLOR.lightened(0.35) if beat else HP_COLOR)
	var bar := Rect2(o + Vector2(8, 1), Vector2(HP_BAR_W, 3))
	draw_rect(bar.grow(1), HP_BACK)
	var frac := clampf(float(p.hp) / maxf(1.0, p.max_hp), 0.0, 1.0)
	draw_rect(Rect2(bar.position, Vector2(roundf(bar.size.x * frac), bar.size.y)), HP_COLOR.lightened(0.2) if beat else HP_COLOR)
	var y := o.y + 7
	y = _draw_items(p, Vector2(o.x, y))
	if bool(p.get(&"crouching")):  # T-100/T-101: agachado
		PixelFont.draw(self, Vector2(o.x, y), UiText.t("hud.crouching"), Color(TEXT, 0.85))
		y += PixelFont.LINE_H
	if low:
		PixelFont.draw(self, Vector2(o.x, y), UiText.t("hud.low_hp"), HP_COLOR.lightened(0.3) if beat else HP_COLOR.lightened(0.15))


func _draw_low_hp_vignette(size_v: Vector2) -> void:
	var a := 0.18 + 0.12 * sin(_t * TAU / 0.8)
	for i in 6:
		var c := Color(0.35, 0.0, 0.0, a * (1.0 - i / 6.0))
		draw_rect(Rect2(i, i, size_v.x - i * 2, size_v.y - i * 2), c, false, 1.0)


## Curativos e kits: ícone e quantidade (apagado quando zero). Retorna o y da próxima linha.
func _draw_items(p: Player, o: Vector2) -> float:
	var x := o.x
	if p.bandages + p.medkits <= 0:
		return o.y  # I6 (T-080): sem curativo nem kit, nada de "0 0"
	for it: StringName in LoadoutUi.HEALS:
		var n := p.item_count(it)
		var a := 1.0 if n > 0 else 0.4
		if it == &"bandage":
			draw_rect(Rect2(x, o.y + 3, 5, 3), Color(0.86, 0.8, 0.66, a))
			draw_rect(Rect2(x + 2, o.y + 3, 1, 3), Color(0.6, 0.5, 0.4, a))
		else:
			draw_rect(Rect2(x, o.y + 2, 5, 5), Color(0.92, 0.92, 0.9, a))
			draw_rect(Rect2(x + 2, o.y + 3, 1, 3), Color(HP_COLOR, a))
			draw_rect(Rect2(x + 1, o.y + 4, 3, 1), Color(HP_COLOR, a))
		var s := str(n)
		PixelFont.draw(self, Vector2(x + 7, o.y), s, Color(TEXT, a))
		x += 7 + PixelFont.measure(s) + 6
	return o.y + PixelFont.LINE_H


## Escolhedor curativo/kit no PC (no toque, os botões são do Touch).
func _draw_item_choice() -> void:
	var rects := ui.item_choice_rects()
	if rects.is_empty():
		return
	var p := ui.player
	for it in rects:
		var r: Rect2 = rects[it]
		draw_rect(r, Color(0.05, 0.05, 0.07, 0.75))
		draw_rect(r, Color(0.5, 0.92, 0.5, 0.85), false, 1.0)
		var label := "%d %s" % [LoadoutUi.HEALS.find(it) + 1, LoadoutUi.heal_label(it, int(p.heal_amounts.get(it, 0)), p.item_count(it))]
		PixelFont.draw_centered(self, r.get_center().x, r.get_center().y - 5, label, TEXT)


# --- Canto direito: arma, pente, reserva, lanterna ---

func _draw_ammo(p: Player, size_v: Vector2) -> void:
	var right := size_v.x - 4 - ui.safe.z
	var top := 4 + ui.safe.y
	if not LoadoutUi.shows_ammo(p.equipped):
		_draw_weapon_name(p, right, top)
		_draw_flashlight(p, right, top)
		return
	# Pente (H7): caixa em pé com as balas empilhadas de baixo para cima, cheias acesas.
	var cap: int = clampi(p.mag_capacity, 1, 12)
	var step := 2 if cap <= 6 else 1
	var box := Rect2(right - 8, top, 7, cap * step + (1 if step == 2 else 2))
	draw_rect(box, Color(0, 0, 0, 0.5))
	draw_rect(box, Color(0.45, 0.45, 0.5), false, 1.0)
	for i in cap:
		var full := i < p.mag  # i = 0 é a bala de baixo
		var y := box.end.y - 2 - i * step
		draw_rect(Rect2(box.position.x + 2, y, 3, 1), Color(0.95, 0.82, 0.45) if full else Color(0.28, 0.28, 0.3))
	var dry := p.mag <= 0
	# Pistola e reserva.
	var res := "+%d" % p.reserve
	var rw := PixelFont.measure(res)
	PixelFont.draw(self, Vector2(right - 14 - rw, top + 2), res, HP_COLOR.lightened(0.3) if dry else TEXT)
	_draw_bits(Vector2(right - 14 - rw - 11, top + 3), GUN, 8, Color(0.7, 0.7, 0.74))
	_draw_flashlight(p, right, top)


## Arma branca em mãos: ícone e nome, sem munição. Sem arma (T-044): só "SEM ARMA", apagado.
func _draw_weapon_name(p: Player, right: float, top: float) -> void:
	var armed := LoadoutUi.has_weapon(p.equipped)
	var name := LoadoutUi.weapon_name(p.equipped)
	var w := PixelFont.measure(name)
	PixelFont.draw(self, Vector2(right - w, top + 2), name, TEXT if armed else DIM)
	var icon := LoadoutUi.weapon_icon(p.equipped)
	if icon.is_empty():
		return
	_draw_bits(Vector2(right - w - 3 - icon.w, top + 4), icon.bits, icon.w, Color(0.78, 0.78, 0.82))


func _draw_flashlight(p: Player, right: float, top: float) -> void:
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
		var lay := start_banner_layout(cx, title, sub, actor_rect(ui.world_to_screen(p.global_position)), size_v.y)
		var r: Rect2 = lay.rect
		var k: int = lay.scale
		draw_rect(r, Color(0, 0, 0, 0.55 * a))
		PixelFont.draw_centered(self, cx, r.position.y + 1, title, Color(col, a), k)
		PixelFont.draw_centered(self, cx, r.position.y + 1 + PixelFont.LINE_H * k + (1 if k == 2 else 0), sub, Color(TEXT, a))


## Retângulo na tela do sprite 48×48 em pé sobre o pé (foot, em px da tela).
static func actor_rect(foot: Vector2) -> Rect2:
	return Rect2(foot.x - 12, foot.y - 46, 24, 50)


## Faixa CONTATO/EMBOSCADA (H9) -> {rect, scale}: grande no lugar de sempre; se cobrir o jogador,
## menor, acima da cabeça (se couber abaixo da mensagem) ou abaixo dos pés.
static func start_banner_layout(cx: float, title: String, sub: String, actor: Rect2, screen_h: float) -> Dictionary:
	var tw := maxi(PixelFont.measure(title, 2), PixelFont.measure(sub))
	var big := Rect2(cx - tw / 2.0 - 6, START_Y - 3, tw + 12, 30)
	if not big.intersects(actor):
		return {rect = big, scale = 2}
	tw = maxi(PixelFont.measure(title), PixelFont.measure(sub))
	var small := Rect2(cx - tw / 2.0 - 4, 0, tw + 8, 2 * PixelFont.LINE_H + 2)
	var above := actor.position.y - 1 - small.size.y
	small.position.y = above if above >= MSG_Y else minf(actor.end.y + 1, screen_h - small.size.y)
	return {rect = small, scale = 1}


# --- Simples ---

const PORTRAIT_BIG := 16
const PORTRAIT_SMALL := 10
const EDGE_DARK := 0.3


## Bordas 30% mais escuras durante a luta.
func _draw_edge_dark(size_v: Vector2) -> void:
	var steps := 10
	for i in steps:
		var a := EDGE_DARK * (1.0 - float(i) / steps)
		var w := 3.0
		draw_rect(Rect2(i * w, i * w, size_v.x - i * w * 2, size_v.y - i * w * 2), Color(0, 0, 0, a), false, w)


func _draw_turn_simple(p: Player, size_v: Vector2) -> void:
	var cx := size_v.x / 2.0
	_draw_queue(cx, 3 + ui.safe.y)
	if is_instance_valid(p.grabbed_by):
		var o := ui.world_to_screen(p.global_position)
		var on := fmod(_t, 0.6) < 0.4
		PixelFont.draw_centered(self, o.x, o.y - 30, UiText.t("banner.grabbed"), Color(CombatUiLogic.BAD_COLOR, 1.0 if on else 0.6))
	if ui.entry_banner_t > 0.0:
		var b := SimpleCombat.entry_banner(ui.turn.kind)
		_draw_big_banner(size_v, b.text, b.color, clampf(ui.entry_banner_t / 0.25, 0.0, 1.0))


## Fila de retratos: o da vez maior e com moldura clara; os seguintes menores e escuros.
func _draw_queue(cx: float, top: float) -> void:
	var order := ui.turn_order()
	if order.is_empty():
		return
	var now = ui.acting_now()
	var sizes: Array = []
	var total := 0.0
	for a in order:
		var big := _same_actor(a, now)
		var sz := PORTRAIT_BIG if big else PORTRAIT_SMALL
		sizes.append(sz)
		total += sz + 6
	total -= 6
	var x := cx - total / 2.0
	var now_rect := Rect2()
	for i in order.size():
		var a = order[i]
		var sz: int = sizes[i]
		var big := sz == PORTRAIT_BIG
		var r := Rect2(roundf(x), top + (PORTRAIT_BIG - sz) / 2.0, sz, sz)
		_draw_portrait(r, a, big)
		if big:
			now_rect = r
		if i < order.size() - 1:
			PixelFont.draw(self, Vector2(r.end.x + 1, top + PORTRAIT_BIG / 2.0 - 5), ">", DIM, 1, false)
		if ui.reinforce_t > 0.0 and i == order.size() - 1 and not SimpleCombat.is_player_entry(a) and fmod(_t, 0.4) < 0.25:
			PixelFont.draw(self, Vector2(r.end.x - 2, r.position.y - 4), "+", CombatUiLogic.BAD_COLOR)
		x += sz + 6
	if now_rect.size.x > 0.0:
		PixelFont.draw_centered(self, now_rect.get_center().x, now_rect.end.y, UiText.t("queue.now"), Color(TEXT, 0.8))


func _same_actor(a: Variant, b: Variant) -> bool:
	if b == null:
		return false
	if SimpleCombat.is_player_entry(a) and SimpleCombat.is_player_entry(b):
		return true
	return typeof(a) == typeof(b) and a == b


## Retrato 16×16 (ou 10×10) desenhado à mão: jogador de casaco azul; infectado de pele pálida.
func _draw_portrait(r: Rect2, a: Variant, big: bool) -> void:
	var player_entry := SimpleCombat.is_player_entry(a)
	var dark := 0.0 if big else 0.45
	draw_rect(r.grow(1), Color(0.95, 0.92, 0.8) if big else Color(0.3, 0.3, 0.32))
	draw_rect(r, Color(0.08, 0.08, 0.1))
	var skin := Color(0.85, 0.7, 0.55) if player_entry else Color(0.62, 0.7, 0.58)
	var body := Color(0.3, 0.42, 0.62) if player_entry else Color(0.42, 0.36, 0.32)
	if not player_entry and a is Object and is_instance_valid(a) and "kind" in a and a.kind == &"runner":
		body = Color(0.5, 0.25, 0.22)
	var u := r.size.x / 16.0
	draw_rect(Rect2(r.position + Vector2(5, 3) * u, Vector2(6, 6) * u), skin.darkened(dark))
	draw_rect(Rect2(r.position + Vector2(3, 10) * u, Vector2(10, 6) * u), body.darkened(dark))
	var eye := Color(0.1, 0.1, 0.1) if player_entry else Color(0.9, 0.15, 0.1)
	draw_rect(Rect2(r.position + Vector2(6, 5) * u, Vector2(1, 1) * maxf(1.0, u)), eye.darkened(dark))
	draw_rect(Rect2(r.position + Vector2(9, 5) * u, Vector2(1, 1) * maxf(1.0, u)), eye.darkened(dark))


func _draw_big_banner(size_v: Vector2, text: String, col: Color, a: float) -> void:
	var cx := size_v.x / 2.0
	var y := size_v.y / 2.0 - 20
	var tw := PixelFont.measure(text, 3)
	draw_rect(Rect2(cx - tw / 2.0 - 8, y - 4, tw + 16, 26), Color(0, 0, 0, 0.6 * a))
	PixelFont.draw_centered(self, cx, y - 3, text, Color(col, a), 3)


func _draw_exit_banner(size_v: Vector2) -> void:
	if ui.exit_banner_t <= 0.0 or ui.exit_banner.is_empty():
		return
	_draw_big_banner(size_v, ui.exit_banner.text, ui.exit_banner.color, clampf(ui.exit_banner_t / 0.25, 0.0, 1.0))


## Linha de resultado embaixo, acima dos botões.
func _draw_result(size_v: Vector2) -> void:
	if ui.result_t <= 0.0 or ui.result.is_empty() or String(ui.result.text) == "":
		return
	var a := clampf(ui.result_t / 0.3, 0.0, 1.0)
	var text: String = ui.result.text
	var k := msg_scale(text, size_v)
	var w := PixelFont.measure(text, k)
	var y := size_v.y - ui.safe.w - SimpleCombat.BTN_ATTACK_H - 14 - (PixelFont.LINE_H * (k - 1))
	draw_rect(Rect2(size_v.x / 2.0 - w / 2.0 - 3, y, w + 6, 9 * k), Color(0, 0, 0, 0.55 * a))
	PixelFont.draw_centered(self, size_v.x / 2.0, y, text, Color(ui.result.color, a), k)


## T-111: texto GRANDE nas mensagens e na linha de resultado, se couber na largura.
static func msg_scale(text: String, size_v: Vector2) -> int:
	var k := UiSettings.text_scale()
	return k if PixelFont.measure(text, k) <= size_v.x - 16 else 1


## Botão MENU no canto (T-041/T-047; toque ou clique, dentro e fora da luta).
func _draw_menu_button(size_v: Vector2) -> void:
	var r := SimpleCombat.menu_button_rect(size_v, ui.safe)
	draw_rect(r, Color(0.05, 0.05, 0.07, 0.62))
	draw_rect(r, Color(0.85, 0.82, 0.72, 0.75), false, 1.0)
	PixelFont.draw_centered(self, r.get_center().x, r.position.y + 2, UiText.t("menu.button"), TEXT)


## Lugar fixo das mensagens (uma por vez, fila em MessageQueue).
func _draw_message(size_v: Vector2) -> void:
	var text := ui.messages.visible_text()
	if text.is_empty():
		return
	var a := ui.messages.alpha()
	var col: Color = ui.messages.current.get("color", TEXT)
	var k := msg_scale(text, size_v)
	var w := PixelFont.measure(text, k)
	var y := MSG_Y + ui.safe.y
	draw_rect(Rect2(size_v.x / 2.0 - w / 2.0 - 3, y, w + 6, 9 * k), Color(0, 0, 0, 0.5 * a))
	PixelFont.draw_centered(self, size_v.x / 2.0, y, text, Color(col, a), k)


## Tela de morte: VOCÊ CAIU, botões CONTINUAR (com checkpoint) e RECOMEÇAR; no PC, o escolhido
## fica com moldura clara.
func _draw_dead(size_v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, size_v), Color(0.1, 0, 0, 0.45))
	var cy := size_v.y / 2.0 - 16
	PixelFont.draw_centered(self, size_v.x / 2.0, cy, UiText.t("hud.dead"), CombatUiLogic.BAD_COLOR, 2)
	var opts := ui.death_options()
	var rects := LoadoutUi.death_rects(size_v, opts)
	for i in opts.size():
		var r: Rect2 = rects[opts[i]]
		var sel := not ui.touch_mode and i == clampi(ui.death_sel, 0, opts.size() - 1)
		draw_rect(r, Color(0.05, 0.03, 0.03, 0.8))
		draw_rect(r, Color(0.95, 0.92, 0.8) if sel else Color(0.6, 0.55, 0.5, 0.8), false, 2.0 if sel else 1.0)
		PixelFont.draw_centered(self, r.get_center().x, r.get_center().y - 5, UiText.t("death.%s" % opts[i]), TEXT if sel or ui.touch_mode else Color(TEXT, 0.7))
	var hint := UiText.t("death.hint_touch") if ui.touch_mode else UiText.t("death.hint_pc")
	PixelFont.draw_centered(self, size_v.x / 2.0, cy + 46, hint, Color(TEXT, 0.75))


func _draw_pc_hints(size_v: Vector2) -> void:
	if ui.in_turn():
		var lines: PackedStringArray
		if ui.is_simple():
			lines = CombatUiLogic.wrap_tokens(SimpleCombat.pc_hint_tokens(ui.actions(), ui.player.mag, not ui.firearm()), int(size_v.x) - 8)
		elif ui.item_choice_open:
			lines = [UiText.t("pc.item_choice")]
		elif ui.ghost_active:
			lines = [UiText.t("hint.ghost_pc")]
		elif ui.show_turn_hints():
			lines = CombatUiLogic.wrap_tokens(CombatUiLogic.pc_hint_tokens(ui.actions(), ui.melee()), int(size_v.x) - 8)
		var top := size_v.y - 3 - lines.size() * PixelFont.LINE_H
		var a := 0.25 if _target_in_band(top - 4) else 0.8  # alvo atrás da linha: quase some
		var y := top
		for line in lines:
			PixelFont.draw_centered(self, size_v.x / 2.0, y, line, Color(TEXT, a))
			y += PixelFont.LINE_H
	elif ui.hint_t > 0.0:
		_draw_hint_line(size_v, " · ".join(explore_hint_tokens(ui, false)), minf(1.0, ui.hint_t))


## Dica de controles da exploração (I4, T-080): só o que vale agora. Sem arma, sem atirar/mirar;
## trocar só com outra arma; curar só com curativo/kit; USAR onde a sala tem interação.
static func explore_hint_tokens(g: GameUi, touch: bool) -> PackedStringArray:
	var out: PackedStringArray = []
	var armed: bool = g.is_bound() and g.turn.has_weapon()
	if touch:
		out.append(UiText.t("hud.hint_touch.move"))
		if armed:
			out.append(UiText.t("hud.hint_touch.aim"))
		return out
	for k in ["move", "run", "light"]:
		out.append(UiText.t("hud.hint_pc." + k))
	if g.is_bound() and g.room.has_method(&"interactable_near"):
		out.append(UiText.t("hud.hint_pc.use"))
	if g.is_bound() and g.player.bandages + g.player.medkits > 0:
		out.append(UiText.t("hud.hint_pc.heal"))
	if g.can_swap_weapon():
		out.append(UiText.t("hud.hint_pc.weapon"))
	out.append(UiText.t("hud.hint_pc.inventory"))  # T-101
	if g.screens.has_map():
		out.append(UiText.t("hud.hint_pc.map"))
	if armed:
		out.append(UiText.t("hud.hint_pc.shoot"))
		out.append(UiText.t("hud.hint_pc.aim"))
	return out


## O alvo do turno está na faixa de baixo da tela (de band_top para baixo)?
func _target_in_band(band_top: float) -> bool:
	var t: Node2D = ui.valid_target()
	return t != null and ui.world_to_screen(t.global_position).y >= band_top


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
