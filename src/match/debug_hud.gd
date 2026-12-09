extends CanvasLayer
## HUD de depuração do T-004 (será trocado pela UI do AG02 na T-005).
## Mostra vida, fôlego, munição; no turno: rodada, vez, alvo e cor do acerto.
## Teclas 1–9 (e 0) fazem as ações do turno; clique ou Tab escolhem o alvo.

const KEY_ACTIONS: Array[StringName] = [&"shoot", &"aim", &"reload", &"push", &"retreat",
	&"item", &"flashlight", &"quiet", &"flee", &"talk"]  # teclas 1..9, 0
const LABELS := {
	&"shoot": "Atirar", &"aim": "Mirar", &"reload": "Recarregar", &"push": "Empurrar",
	&"retreat": "Recuar", &"item": "Item", &"flashlight": "Lanterna", &"quiet": "Quieto",
	&"flee": "Fugir", &"talk": "Falar",
}
const TIER_COLORS := {&"firm": Color(0.4, 0.95, 0.45), &"uncertain": Color(1.0, 0.82, 0.3), &"hard": Color(1.0, 0.35, 0.3)}
const TIER_NAMES := {&"firm": "firme", &"uncertain": "incerto", &"hard": "difícil"}
const KIND_NAMES := {&"contact": "contato", &"ambush": "emboscada", &"surprise": "ataque surpresa"}
const RESULT_NAMES := {&"cleared": "derrubados", &"lost": "despistados", &"fled": "fugiu", &"dead": "caiu", &"aborted": "interrompido"}

var room: Node
var target: Node2D = null
var _log := ""
var _flash := ""
var _flash_t := 0.0
var _label: RichTextLabel
var _bars: Control


func setup(p_room: Node) -> void:
	room = p_room
	var turn: TurnController = room.turn
	turn.encounter_started.connect(func(k): _log = "Encontro: " + KIND_NAMES.get(k, String(k)))
	turn.action_resolved.connect(_on_action)
	turn.encounter_ended.connect(func(r): _log = "Fim do encontro: " + RESULT_NAMES.get(r, String(r)); target = null)


func _ready() -> void:
	layer = 10
	_label = RichTextLabel.new()
	_label.bbcode_enabled = true
	_label.fit_content = true
	_label.scroll_active = false
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.position = Vector2(4, 10)
	_label.size = Vector2(376, 120)
	_label.add_theme_font_size_override(&"normal_font_size", 8)
	_label.add_theme_constant_override(&"line_separation", -2)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_label.add_theme_constant_override(&"outline_size", 2)
	add_child(_label)
	_bars = Control.new()
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars.draw.connect(_draw_bars)
	add_child(_bars)


func select(t: Node2D) -> void:
	target = t


func flash(text: String) -> void:
	_flash = text
	_flash_t = 1.2


func _unhandled_input(event: InputEvent) -> void:
	if room == null or not room.turn.active:
		return
	var turn: TurnController = room.turn
	for i in KEY_ACTIONS.size():
		if event.is_action_pressed(StringName("turn_action_%d" % ((i + 1) % 10))):
			_act(KEY_ACTIONS[i])
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed(&"target_next"):
		_cycle_target(turn)
	elif event.is_action_pressed(&"shoot"):
		var t: Node2D = room.infected_at(room.get_global_mouse_position())
		if t and turn.is_participant(t):
			target = t
	get_viewport().set_input_as_handled()


func _act(action: StringName) -> void:
	var turn: TurnController = room.turn
	if not is_instance_valid(target) or not turn.is_participant(target):
		target = null
	var info := turn.do_action(action, target, room.get_global_mouse_position())
	if not info.ok:
		flash("%s indisponível" % LABELS.get(action, action))


func _cycle_target(turn: TurnController) -> void:
	if turn.participants.is_empty():
		return
	var i := turn.participants.find(target)
	target = turn.participants[(i + 1) % turn.participants.size()]


func _on_action(info: Dictionary) -> void:
	var a: StringName = info.action
	if info.actor is StringName:
		var t := LABELS.get(a, String(a)) as String
		if a == &"shoot":
			if info.get("dry", false):
				t += ": clique seco"
			else:
				t += ": %s (%s)" % ["acertou %d" % info.get("damage", 0) if info.get("hit", false) else "errou", TIER_NAMES.get(info.get("tier"), "")]
				if info.get("downed", false):
					t += ", derrubado"
		elif a == &"quiet":
			t += ": %d perderam o rastro" % info.get("lost", []).size()
		elif a == &"item":
			t += ": +%d" % info.get("heal", 0)
		if info.has("grab_penalty"):
			t += " (agarrado: -%d)" % info.grab_penalty
		_log = "Você: " + t
	else:
		var who: String = "corredor" if info.actor.kind == &"runner" else "comum"
		var names := {&"advance": "avança", &"attack": "ataca", &"grab": "agarra", &"scream": "grita",
			&"leap_back": "salta para trás", &"hesitate": "hesita", &"idle": "parado", &"sit": "senta"}
		var line := "%s %s" % [who, names.get(a, String(a))]
		if int(info.get("damage", 0)) > 0:
			line += " (-%d)" % int(info.damage)
		_log = _log + " | " + line if _log.begins_with("Você") or _log.contains("|") else line


func _process(delta: float) -> void:
	if room == null:
		return
	_flash_t = maxf(0.0, _flash_t - delta)
	var p: Player = room.player
	var turn: TurnController = room.turn
	var lines: PackedStringArray = []
	lines.append("Vida %d   Tambor %d/%d  reserva %d   Curativo %d  Kit %d   Lanterna %s%s" % [
		p.hp, p.mag, p.mag_capacity, p.reserve, p.bandages, p.medkits,
		"lig." if p.flashlight_on else "desl.", "   CANSADO" if p.tired else ""])
	if turn.active:
		var whose := "jogador" if turn.whose == &"player" else "infectados"
		lines.append("[color=#e8d080]RODADA %d · vez: %s · %s%s%s[/color]" % [turn.round_num, whose,
			KIND_NAMES.get(turn.kind, ""), " · MIRANDO" if p.aimed else "", " · AGARRADO" if is_instance_valid(p.grabbed_by) else ""])
		if not is_instance_valid(target) or not turn.is_participant(target):
			target = turn.participants[0] if not turn.participants.is_empty() else null
		if target:
			var tier := turn.hit_tier_for(target)
			var col: Color = TIER_COLORS[tier]
			var band := CombatRules.band(p.global_position.distance_to(target.global_position))
			lines.append("Alvo: %s  vida %d  %s  [color=#%s]%s[/color]" % ["corredor" if target.kind == &"runner" else "comum",
				target.hp, ["Perto", "Médio", "Longe"][band] if band >= 0 else "fora", col.to_html(false), TIER_NAMES[tier]])
		var avail := turn.available_actions()
		var keys: PackedStringArray = []
		for i in KEY_ACTIONS.size():
			var a := KEY_ACTIONS[i]
			if a == &"talk" and not avail.has(a):
				continue
			var c := "ffffff" if avail.has(a) else "555555"
			keys.append("[color=#%s]%d %s[/color]" % [c, (i + 1) % 10, LABELS[a]])
		lines.append(" ".join(keys))
		lines.append("[color=#909090]clique/Tab: alvo · 5 recua até o mouse[/color]")
	else:
		lines.append("[color=#909090]WASD anda · Shift corre · F lanterna · clique atira · botão dir. mira alguém[/color]")
	if _log != "":
		lines.append(_log)
	if _flash_t > 0.0:
		lines.append("[color=#ffaa66]%s[/color]" % _flash)
	if p.hp <= 0:
		lines.append("[color=#ff5050]Você caiu. Enter reinicia.[/color]")
	_label.text = "\n".join(lines)
	_bars.queue_redraw()


## Fôlego em 4 tracinhos (GDD 4.1), no canto de cima.
func _draw_bars() -> void:
	var p: Player = room.player if room else null
	if p == null:
		return
	for i in 4:
		var fill := clampf(p.stamina - i, 0.0, 1.0)
		var r := Rect2(4 + i * 9, 4, 8, 3)
		_bars.draw_rect(r, Color(0.15, 0.15, 0.15))
		var c := Color(0.85, 0.5, 0.3) if p.tired else Color(0.85, 0.85, 0.8)
		_bars.draw_rect(Rect2(r.position, Vector2(r.size.x * fill, r.size.y)), c)
