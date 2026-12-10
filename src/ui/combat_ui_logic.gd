class_name CombatUiLogic
## Funções puras da interface do combate: cores, botões visíveis, textos e posições.
## Não decide regras: só traduz o que o TurnController informa.

const TIER_COLORS := {
	&"firm": Color(0.45, 0.95, 0.5),
	&"uncertain": Color(1.0, 0.8, 0.25),
	&"hard": Color(1.0, 0.3, 0.25),
}
const MSG_COLOR := Color(0.92, 0.9, 0.82)
const BAD_COLOR := Color(1.0, 0.4, 0.32)
const GOOD_COLOR := Color(0.6, 0.95, 0.6)

## Botões de toque do turno, na ordem dos lugares fixos.
const TURN_BUTTONS: Array[StringName] = [&"shoot", &"aim", &"reload", &"use", &"item", &"flashlight", &"quiet", &"flee"]
const EXPLORE_BUTTONS: Array[StringName] = [&"flashlight", &"use"]

const BTN_W := 42
const BTN_H := 24
const BTN_BIG_H := 32
const BTN_GAP := 4
const EDGE_PAD := 4


## Cor da mira para a faixa de acerto (decisão 13).
static func tier_color(tier: StringName) -> Color:
	return TIER_COLORS.get(tier, TIER_COLORS[&"hard"])


## Cor da mira direto da chance (usa a mesma faixa das regras).
static func chance_color(chance: int) -> Color:
	return tier_color(CombatRules.hit_tier(chance))


## Ação de USAR (E/Espaço/botão USAR): empurrar tem prioridade sobre falar.
static func use_action(actions: Array) -> StringName:
	if actions.has(&"push"):
		return &"push"
	if actions.has(&"talk"):
		return &"talk"
	return &""


## Ações do turno que a UI oferece: RECARREGAR só com arma de fogo em mãos; com arma branca ou
## sem arma ele some (T-028), mesmo que a pistola esteja no inventário.
static func shown_actions(actions: Array, firearm: bool) -> Array[StringName]:
	var out: Array[StringName] = []
	for a in actions:
		if firearm or a != &"reload":
			out.append(a)
	return out


## Ação do TurnController que o botão faz ("" se nenhuma).
static func button_action(button: StringName, actions: Array) -> StringName:
	if button == &"use":
		return use_action(actions)
	return button if actions.has(button) else &""


## Botões de toque visíveis no turno: só os disponíveis (somem em vez de ficar cinza).
static func turn_buttons(actions: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for b in TURN_BUTTONS:
		if button_action(b, actions) != &"":
			out.append(b)
	return out


## Rótulo do botão (USAR mostra o que vai fazer). Com arma branca, ATIRAR vira ATACAR.
static func button_label(button: StringName, melee := false) -> String:
	if button == &"shoot" and melee:
		return UiText.t("act.attack")
	return UiText.t("act.%s" % button)


static func button_sub_label(button: StringName, actions: Array) -> String:
	if button == &"use":
		var a := use_action(actions)
		return UiText.t("act.%s" % a) if a != &"" else ""
	return ""


## Faixa de cima: "RODADA N · SUA VEZ / ELES AGEM".
static func turn_banner(round_num: int, whose: StringName) -> String:
	var who := UiText.t("turn.yours") if whose == &"player" else UiText.t("turn.theirs")
	return "%s · %s" % [UiText.t("turn.round", {n = round_num}), who]


static func start_title(kind: StringName) -> String:
	return UiText.t("turn.start.%s" % kind)


static func start_sub(kind: StringName) -> String:
	return UiText.t("turn.start.%s_sub" % kind)


static func start_color(kind: StringName) -> Color:
	return BAD_COLOR if kind == &"ambush" else (GOOD_COLOR if kind == &"surprise" else MSG_COLOR)


static func end_text(result: StringName) -> String:
	return UiText.t("turn.end.%s" % result)


static func band_name(band: int) -> String:
	return UiText.t(["turn.band.near", "turn.band.mid", "turn.band.far"][band]) if band >= 0 and band <= 2 else ""


## Mensagem curta da ação do jogador. Retorna {text, color}.
static func player_message(info: Dictionary) -> Dictionary:
	var a: StringName = info.get("action", &"")
	var text := ""
	var color := MSG_COLOR
	match a:
		&"shoot":
			if info.get("dry", false):
				text = UiText.t("msg.dry")
				color = BAD_COLOR
			elif info.get("hit", false):
				text = UiText.t("msg.hit")
				if info.get("downed", false):
					text += " · " + UiText.t("msg.downed")
				color = tier_color(info.get("tier", &"firm"))
			else:
				text = UiText.t("msg.miss")
				color = tier_color(info.get("tier", &"hard"))
		&"aim":
			text = UiText.t("msg.aim")
		&"reload":
			text = UiText.t("msg.reload", {n = int(info.get("loaded", 0))})
			if info.get("auto_reload", false):
				text = UiText.t("msg.auto_reload") + " · " + text
		&"push":
			text = UiText.t("msg.push")
		&"retreat":
			text = UiText.t("msg.retreat_blocked") if info.get("blocked", false) else UiText.t("msg.retreat")
		&"item":
			text = UiText.t("msg.item_%s" % info.get("item", &"bandage"), {n = int(info.get("heal", 0))})
			color = GOOD_COLOR
		&"flashlight":
			text = UiText.t("msg.light_on") if info.get("on", false) else UiText.t("msg.light_off")
		&"quiet":
			var n: int = (info.get("lost", []) as Array).size()
			text = UiText.t("msg.quiet", {n = n}) if n > 0 else UiText.t("msg.quiet_none")
		&"talk":
			text = UiText.t("msg.talk")
		&"flee":
			text = UiText.t("msg.flee")
		_:
			text = String(a).to_upper()
	if info.has("grab_penalty"):
		text += " · " + UiText.t("msg.grab_penalty", {n = int(info.grab_penalty)})
		color = BAD_COLOR
	return {text = text, color = color}


## Mensagem curta da ação de um infectado ("COMUM AGARRA -15").
static func enemy_message(kind: StringName, action: StringName, damage: int) -> String:
	var s := "%s %s" % [UiText.t("enemy.%s" % kind), UiText.t("enemy.%s" % action)]
	if damage > 0:
		s += " -%d" % damage
	return s


## Lugares fixos dos botões de toque (Rect2 em px do viewport).
## size: tamanho do viewport; safe: margens da área segura (x esq, y cima, z dir, w baixo).
static func button_rects(size: Vector2, safe := Vector4.ZERO, exploring := false) -> Dictionary:
	var right := size.x - safe.z - EDGE_PAD
	var bottom := size.y - safe.w - EDGE_PAD
	var left := safe.x + EDGE_PAD
	var col := func(c: int) -> float: return right - (c + 1) * BTN_W - c * BTN_GAP
	var row0 := bottom - BTN_BIG_H
	var row1 := row0 - BTN_GAP - BTN_H
	var row2 := row1 - BTN_GAP - BTN_H
	var row3 := row2 - BTN_GAP - BTN_H
	if exploring:
		return {
			&"use": Rect2(col.call(0), row2, BTN_W, BTN_H),
			&"flashlight": Rect2(col.call(0), row3, BTN_W, BTN_H),
		}
	var top := safe.y + 44.0
	return {
		&"shoot": Rect2(col.call(0), row0, BTN_W, BTN_BIG_H),
		&"use": Rect2(col.call(1), row0 + BTN_BIG_H - BTN_H, BTN_W, BTN_H),
		&"aim": Rect2(col.call(0), row1, BTN_W, BTN_H),
		&"reload": Rect2(col.call(1), row1, BTN_W, BTN_H),
		&"item": Rect2(col.call(2), row1, BTN_W, BTN_H),
		&"flashlight": Rect2(col.call(0), row2, BTN_W, BTN_H),
		&"flee": Rect2(left, top, BTN_W, BTN_H),
		&"quiet": Rect2(left, top + BTN_H + BTN_GAP, BTN_W, BTN_H),
	}


## Margens da área segura em px do viewport (x esq, y cima, z dir, w baixo).
static func safe_margins(window_size: Vector2, safe_rect: Rect2, viewport_size: Vector2) -> Vector4:
	if safe_rect.size.x <= 0.0 or safe_rect.size.y <= 0.0 or window_size.x <= 0.0 or window_size.y <= 0.0:
		return Vector4.ZERO
	var k := viewport_size.y / window_size.y
	var l := maxf(0.0, safe_rect.position.x)
	var t := maxf(0.0, safe_rect.position.y)
	var r := maxf(0.0, window_size.x - safe_rect.end.x)
	var b := maxf(0.0, window_size.y - safe_rect.end.y)
	return Vector4(ceilf(l * k), ceilf(t * k), ceilf(r * k), ceilf(b * k))


## Retrato (mais alto que largo): pede para girar o aparelho.
static func needs_rotation(window_size: Vector2) -> bool:
	return window_size.y > window_size.x


## Ponto na borda do retângulo (com margem) na direção de target, a partir do centro.
static func edge_point(rect: Rect2, target: Vector2, margin := 8.0) -> Vector2:
	var r := rect.grow(-margin)
	var c := r.get_center()
	var d := target - c
	if d == Vector2.ZERO:
		return c
	var sx := (r.size.x / 2.0) / absf(d.x) if d.x != 0.0 else INF
	var sy := (r.size.y / 2.0) / absf(d.y) if d.y != 0.0 else INF
	return c + d * minf(sx, sy)


## Dicas de teclado do turno no PC: só as ações disponíveis agora.
static func pc_hint_tokens(actions: Array, melee := false) -> PackedStringArray:
	var out: PackedStringArray = []
	if actions.is_empty():
		return out
	if actions.has(&"shoot"):
		out.append(UiText.t("pc.attack" if melee else "pc.shoot"))
		out.append(UiText.t("pc.target"))
	for a in [&"aim", &"reload"]:
		if actions.has(a):
			out.append(UiText.t("pc.%s" % a))
	var use := use_action(actions)
	if use != &"":
		out.append(UiText.t("pc.%s" % use))
	for a in [&"retreat", &"item", &"flashlight", &"quiet", &"flee"]:
		if actions.has(a):
			out.append(UiText.t("pc.%s" % a))
	out.append(UiText.t("pc.weapon"))
	return out


## Junta os pedaços com " · " em linhas que cabem em max_px (fonte pixel, escala 1).
static func wrap_tokens(tokens: PackedStringArray, max_px: int) -> PackedStringArray:
	var lines: PackedStringArray = []
	var line := ""
	for tok in tokens:
		var next := tok if line == "" else line + " · " + tok
		if line != "" and PixelFont.measure(next) > max_px:
			lines.append(line)
			line = tok
		else:
			line = next
	if line != "":
		lines.append(line)
	return lines
