class_name SimpleCombat
## Interface do combate simplificado (T-033; combate-simplificado.md 1–7, 9): funções puras e a
## ponte para o contrato do AG01 (turn.mode, room.set_combat_mode, turn.turn_order,
## actor_started, turn.unavailable_reason). Enquanto o TurnController não tiver essas peças,
## usa um dublê com o que ele já expõe. Não decide regras.

const MODE_SIMPLE := &"simple"
const MODE_CLASSIC := &"classic"

## Botões do turno simples: Item à esquerda; Empurrar, Fugir e ATACAR à direita.
const BUTTONS: Array[StringName] = [&"item", &"push", &"flee", &"attack"]
const HP_PER_PIP := 10

const BTN_W := 54
const BTN_H := 26
const BTN_ATTACK_W := 64
const BTN_ATTACK_H := 34
const BTN_GAP := 4
const EDGE_PAD := 4
const MODE_BTN := Vector2(46, 14)

const WHITE := Color(0.95, 0.94, 0.9)
const GREY := Color(0.62, 0.62, 0.66)
const ORANGE := Color(1.0, 0.62, 0.25)
const RED := Color(1.0, 0.3, 0.25)
const GREEN := Color(0.5, 0.92, 0.5)
const YELLOW := Color(1.0, 0.86, 0.3)

## Intenção -> [chave da palavra, cor] (item 6).
const INTENT_WORDS := {
	&"advance": ["intent.advance", ORANGE],
	&"attack": ["intent.attack", RED],
	&"grab": ["intent.grab", RED],
	&"hesitate": ["intent.hesitate", GREY],
	&"scream": ["intent.scream", ORANGE],
	&"leap_back": ["intent.leap_back", GREY],
	&"sit": ["intent.calm", GREEN],
	&"idle": ["intent.calm", GREEN],
}


# --- Contrato com a partida (AG01) ---

## Ordem da rodada (turn.turn_order()): vazio fora da luta.
static func turn_order(turn: TurnController) -> Array:
	return turn.turn_order() if turn != null and turn.active else []


static func is_player_entry(entry: Variant) -> bool:
	return entry is Player


## Ação do TurnController que o botão faz ("" se nenhuma). ATACAR vira recarregar com tambor vazio,
## só com arma de fogo: com arma branca (melee) ATACAR é sempre golpe (T-026).
static func button_action(button: StringName, actions: Array, mag: int, melee := false) -> StringName:
	if button == &"attack":
		if melee:
			return &"shoot" if actions.has(&"shoot") else &""
		if mag <= 0 and actions.has(&"reload"):
			return &"reload"
		if actions.has(&"shoot"):
			return &"shoot"
		return &"reload" if actions.has(&"reload") else &""
	return button if actions.has(button) else &""


## ATACAR mostra RECARREGAR com o tambor vazio (só com arma de fogo).
static func button_label(button: StringName, mag: int, melee := false) -> String:
	if button == &"attack" and mag <= 0 and not melee:
		return UiText.t("act.reload_full")
	return UiText.t("act.%s" % button)


## Motivo de o botão estar apagado (&"" = disponível), por turn.unavailable_reason.
## ATACAR com tambor vazio vira recarregar: vale o motivo do recarregar. Com arma branca, vale o
## do golpe (nobody_near, far, no_stamina).
static func reason_id(turn: TurnController, button: StringName, target: Node = null) -> StringName:
	if turn == null:
		return &"wait"
	if button == &"attack":
		var why := turn.unavailable_reason(&"shoot", target)
		if why == &"empty" and not LoadoutUi.is_melee(turn):
			return turn.unavailable_reason(&"reload")
		return why
	return turn.unavailable_reason(button)  # empurrar: quem estiver a Perto


## Texto do motivo (1–2 palavras).
static func reason_text(id: StringName) -> String:
	if id == &"":
		return ""
	var key := "reason.%s" % id
	var s := UiText.t(key)
	return String(id).to_upper().replace("_", " ") if s == key else s


# --- HP em gomos e intenção ---

## [cheios, total] de gomos de 10 HP.
static func hp_pips(hp: int, max_hp: int) -> Vector2i:
	var total := maxi(1, ceili(float(max_hp) / HP_PER_PIP))
	return Vector2i(clampi(ceili(float(maxi(hp, 0)) / HP_PER_PIP), 0, total), total)


## Palavra e cor da intenção. lit = falso (escuro) ou sem intenção: "?" branco.
static func intent_word(action: StringName, lit: bool) -> Dictionary:
	if not lit or not INTENT_WORDS.has(action):
		return {text = "?", color = WHITE}
	var w: Array = INTENT_WORDS[action]
	return {text = UiText.t(w[0]), color = w[1]}


# --- Feedback ---

## Número que sobe sobre quem levou dano ({text, color, on_player}); vazio se nada a mostrar.
static func popup_for(info: Dictionary) -> Dictionary:
	var player_acted: bool = info.get("actor") is StringName
	if player_acted:
		if info.get("action") != &"shoot" or info.get("dry", false):
			return {}
		if not info.get("hit", false):
			return {text = UiText.t("pop.miss"), color = GREY, on_player = false}
		var dmg := int(info.get("damage", 0))
		var point_blank := int(info.get("band", 1)) == CombatRules.BAND_NEAR
		return {text = "-%d" % dmg, color = YELLOW if point_blank else WHITE, on_player = false}
	var d := int(info.get("damage", 0))
	if d <= 0:
		return {}
	return {text = "-%d" % d, color = RED, on_player = true}


## Linha de resultado ({text, color}); texto vazio = nada. remaining: gomos que faltam no alvo.
static func result_line(info: Dictionary, remaining := -1) -> Dictionary:
	if not (info.get("actor") is StringName):
		match info.get("action", &""):
			&"grab":
				return {text = UiText.t("res.grabbed"), color = RED}
			&"attack":
				return {text = UiText.t("res.hit_you"), color = RED}
		return {text = "", color = WHITE}
	if not info.get("ok", true):
		return {text = "", color = WHITE}
	match info.get("action", &""):
		&"shoot":
			if info.get("dry", false):
				return {text = UiText.t("msg.dry"), color = RED}
			if not info.get("hit", false):
				return {text = UiText.t("res.miss"), color = GREY}
			if info.get("downed", false) or remaining == 0:
				return {text = UiText.t("res.downed"), color = GREEN}
			return {text = UiText.t("res.hit", {n = remaining}), color = WHITE}
		&"reload":
			if info.get("auto_reload", false):
				return {text = UiText.t("msg.auto_reload"), color = WHITE}
			return {text = UiText.t("msg.reload", {n = int(info.get("loaded", 0))}), color = WHITE}
		&"push":
			return {text = UiText.t("res.push"), color = WHITE}
		&"item":
			return {text = UiText.t("res.item_%s" % info.get("item", &"bandage"), {n = int(info.get("heal", 0))}), color = GREEN}
		&"flee":
			return {text = UiText.t("msg.flee"), color = WHITE}
	var tk := String(info.get("text_key", ""))
	if tk != "" and UiText.t(tk) != tk:
		return {text = UiText.t(tk), color = WHITE}  # outras ações: o texto que a partida indicar
	return {text = "", color = WHITE}


## Banner de entrada: COMBATE! ou EMBOSCADA! (vermelho).
static func entry_banner(kind: StringName) -> Dictionary:
	if kind == &"ambush":
		return {text = UiText.t("banner.ambush"), color = RED}
	return {text = UiText.t("banner.combat"), color = WHITE}


## Banner de saída (vazio para morte/aborto: a tela de queda já fala).
static func exit_banner(result: StringName) -> Dictionary:
	match result:
		&"fled":
			return {text = UiText.t("banner.fled"), color = WHITE}
		&"cleared":
			return {text = UiText.t("banner.cleared"), color = GREEN}
		&"lost":
			return {text = UiText.t("banner.lost"), color = GREY}
	return {}


static func mode_label(mode: StringName) -> String:
	return UiText.t("mode.simple") if mode == MODE_SIMPLE else UiText.t("mode.classic")


static func other_mode(mode: StringName) -> StringName:
	return MODE_CLASSIC if mode == MODE_SIMPLE else MODE_SIMPLE


## Dicas de teclado no simples (PC).
static func pc_hint_tokens(actions: Array, mag: int, melee := false) -> PackedStringArray:
	var out: PackedStringArray = []
	if actions.is_empty():
		return out
	if button_action(&"attack", actions, mag, melee) == &"reload":
		out.append(UiText.t("pc.attack_reload"))
	elif actions.has(&"shoot"):
		out.append(UiText.t("pc.attack"))
	if actions.has(&"shoot"):
		out.append(UiText.t("pc.target"))
	for a in [&"push", &"item", &"flee"]:
		if actions.has(a):
			out.append(UiText.t("pc.%s" % a))
	out.append(UiText.t("pc.weapon"))
	return out


# --- Lugares na tela ---

## Botões do turno simples (Rect2 em px do viewport).
static func button_rects(size: Vector2, safe := Vector4.ZERO) -> Dictionary:
	var right := size.x - safe.z - EDGE_PAD
	var bottom := size.y - safe.w - EDGE_PAD
	var left := safe.x + EDGE_PAD
	var attack := Rect2(right - BTN_ATTACK_W, bottom - BTN_ATTACK_H, BTN_ATTACK_W, BTN_ATTACK_H)
	var flee := Rect2(attack.position.x - BTN_GAP - BTN_W, bottom - BTN_H, BTN_W, BTN_H)
	var push := Rect2(flee.position.x - BTN_GAP - BTN_W, bottom - BTN_H, BTN_W, BTN_H)
	return {
		&"item": Rect2(left, bottom - BTN_H, BTN_W, BTN_H),
		&"push": push,
		&"flee": flee,
		&"attack": attack,
	}


## Botão MODO (canto direito, abaixo da lanterna); o rótulo do modo fica à esquerda dele.
static func mode_button_rect(size: Vector2, safe := Vector4.ZERO) -> Rect2:
	return Rect2(size.x - safe.z - EDGE_PAD - MODE_BTN.x, safe.y + 26, MODE_BTN.x, MODE_BTN.y)
