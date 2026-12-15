extends Control
## Controles de toque (decisão 8; combate-turnos 10). Exploração: joystick esquerdo flutuante
## (andar; borda = correr), direito (mirar; além da metade = atirar, GDD 3), botões LUZ e USAR
## (acende com algo por perto); tocar num infectado mira nele (abre o encontro). Turno: tocar no
## infectado escolhe o alvo; botões grandes que somem quando indisponíveis; o joystick
## esquerdo arrasta o fantasma do recuar e soltar confirma. Simples (T-033): 4 botões fixos (Item;
## Empurrar, Fugir, ATACAR) apagados com o motivo quando indisponíveis; botão REINICIAR (T-041).
## T-026: CURA e ARMA na exploração, ARMA na luta, escolhedor curativo/kit e botões da tela de morte.
## T-101: ITENS e MAPA (exploração, abaixo do MENU) abrem as telas de inventário e mapa.
## Toques tratados direto (multitoque), sem depender do mouse sintético.

const STICK_R := 20.0
const KNOB_R := 7.0
const RUN_AT := 0.9  # joystick esquerdo além disso: correr
const RETREAT_MIN := 0.3  # soltar abaixo disso cancela o recuar
const SHOOT_AT := 0.5  # joystick direito além disso (exploração): atira uma vez
## T-114: toque no mundo (infectado, objeto) só vale como toque curto: arrastar além disso vira
## joystick (o polegar que vai andar não abre luta nem porta). Perto de um botão sem acertá-lo,
## o toque é engolido (não vira joystick nem tiro sem querer).
const TAP_SLOP := 6.0
const BUTTON_DEADZONE := 8.0
const MOVE_ACTIONS := [&"move_left", &"move_right", &"move_up", &"move_down"]

## No turno clássico, ATIRAR/ATACAR e USAR ficam na tela mesmo indisponíveis, com o motivo (H4).
const ALWAYS_TURN_BUTTONS: Array[StringName] = [&"shoot", &"use"]

const BTN_BG := Color(0.05, 0.05, 0.07, 0.62)
const BTN_EDGE := Color(0.85, 0.82, 0.72, 0.75)
const BTN_TEXT := Color(0.95, 0.92, 0.84)
const BTN_DIM := Color(0.6, 0.6, 0.6, 0.45)

var ui: GameUi
## turn: o toque começou na vez do jogador (só esse arrasta o fantasma; quem vinha andando não recua sem querer).
var left := {active = false, index = -1, origin = Vector2.ZERO, vec = Vector2.ZERO, turn = false, fired = false}
## fired: já atirou neste empurrão (rearma ao voltar abaixo de SHOOT_AT).
var right := {active = false, index = -1, origin = Vector2.ZERO, vec = Vector2.ZERO, turn = false, fired = false}
var pressed := {}  # índice do toque -> id do botão
## T-114: toque no mundo esperando soltar (índice, posição); arrastou: vira joystick.
var tap := {index = -1, pos = Vector2.ZERO}
var _swallowed := {}  # índices de toques engolidos perto dos botões
var _driving := false  # este nó está apertando as ações de andar


func _ready() -> void:
	ui = get_parent() as GameUi
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## Botões visíveis agora -> Rect2.
func visible_buttons() -> Dictionary:
	var out := {}
	if ui == null or not ui.is_bound() or not ui.touch_mode or ui.is_dead():
		return out
	var size_v := _screen_size()
	if ui.in_turn():
		if not ui.players_turn() or ui.input_locked():
			return out
		if ui.is_simple():
			out = SimpleCombat.button_rects(size_v, ui.safe)
		else:
			var rects := CombatUiLogic.button_rects(size_v, ui.safe, false)
			for b in CombatUiLogic.turn_buttons(ui.actions()):
				out[b] = rects[b]
			for b in ALWAYS_TURN_BUTTONS:  # H4: não somem; apagados com o motivo
				out[b] = rects[b]
		if ui.can_swap_weapon():
			out[&"weapon"] = LoadoutUi.weapon_rect_turn(size_v, ui.safe, ui.is_simple())
		out.merge(ui.item_choice_rects(), true)
	else:
		out = CombatUiLogic.button_rects(size_v, ui.safe, true)
		var extra := LoadoutUi.explore_rects(size_v, ui.safe)
		if ui.can_heal_explore():
			out[&"heal"] = extra[&"heal"]
		if ui.can_swap_weapon():
			out[&"weapon"] = extra[&"weapon"]
		var scr := screen_button_rects(size_v, ui.safe)
		if ui.can_open_screen():
			out[&"inventory"] = scr[&"inventory"]
		if ui.can_open_map():
			out[&"map"] = scr[&"map"]
	return out


## T-101: botões ITENS e MAPA, lado a lado abaixo do MENU (coluna da direita).
static func screen_button_rects(size_v: Vector2, safe := Vector4.ZERO) -> Dictionary:
	var menu := SimpleCombat.menu_button_rect(size_v, safe)
	var w := CombatUiLogic.BTN_W
	var h := CombatUiLogic.BTN_H
	var y := menu.end.y + CombatUiLogic.BTN_GAP
	var x := menu.end.x - w
	return {&"map": Rect2(x, y, w, h), &"inventory": Rect2(x - w - CombatUiLogic.BTN_GAP, y, w, h)}


## Tamanho da tela; fora da árvore (testes), o da resolução base.
func _screen_size() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(384, 216)


## Botões da tela de morte (CONTINUAR/RECOMEÇAR) -> Rect2.
func death_buttons() -> Dictionary:
	if ui == null or not ui.is_dead():
		return {}
	return LoadoutUi.death_rects(_screen_size(), ui.death_options())


## I1 (T-080): a troca de mapa (porta/trilha) recarrega a cena com o dedo no joystick. As ações
## de andar são globais (Input): soltar ao sair da árvore, senão o jogador anda sozinho no mapa
## novo. O toque que começou na cena velha é ignorado pelo nó novo (índice desconhecido).
func _exit_tree() -> void:
	release_all()


func release_all() -> void:
	left.active = false
	right.active = false
	left.vec = Vector2.ZERO
	right.vec = Vector2.ZERO
	pressed.clear()
	tap.index = -1
	_swallowed.clear()
	_release_move()


func _input(event: InputEvent) -> void:
	if ui == null:
		return
	ui.note_input(event)
	if not ui.is_bound() or ui.rotate_overlay.visible:
		return
	if event is InputEventScreenTouch:
		_on_touch(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_on_drag(event)
		get_viewport().set_input_as_handled()


func _on_touch(ev: InputEventScreenTouch) -> void:
	var pos := ev.position
	if ev.pressed:
		if ui.is_dead():
			var dbs := death_buttons()
			for o in dbs:
				if (dbs[o] as Rect2).grow(4).has_point(pos):
					ui.choose_death(o)
			return
		var buttons := visible_buttons()
		for id in buttons:
			if (buttons[id] as Rect2).grow(2).has_point(pos):
				pressed[ev.index] = id
				return
		if ui.item_choice_open:
			ui.close_item_choice()  # tocar fora do escolhedor fecha
			return
		if ui.press_menu_button(pos, true):
			return
		if near_button(pos):
			_swallowed[ev.index] = true
			return
		if ui.input_locked():
			return
		if ui.in_turn():
			var e: Node2D = ui.room.infected_at(ui.screen_to_world(pos), ui.PICK_TOUCH_PX)
			if e and ui.turn.is_participant(e):
				ui.select(e)
				return
		elif tap.index < 0 and has_tap_target(pos):
			tap.index = ev.index
			tap.pos = pos
			return
		_start_stick(ev.index, pos)
		return
	# Soltou.
	if _swallowed.has(ev.index):
		_swallowed.erase(ev.index)
		return
	if tap.index == ev.index:
		tap.index = -1
		if not ui.in_turn() and not ui.input_locked() and not ui.tap_explore(tap.pos):
			tap_interactable(tap.pos)
		return
	if pressed.has(ev.index):
		var id: StringName = pressed[ev.index]
		pressed.erase(ev.index)
		var buttons := visible_buttons()
		if buttons.has(id) and (buttons[id] as Rect2).grow(6).has_point(pos):
			_press(id)
		return
	if left.active and left.index == ev.index:
		if left.turn and ui.in_turn() and left.vec.length() >= RETREAT_MIN and ui.actions().has(&"retreat"):
			ui.confirm_retreat(ui.input_to_world(left.vec) * ui.retreat_px())
		left.active = false
		left.vec = Vector2.ZERO
		ui.ghost_active = false
		ui.ghost_offset = Vector2.ZERO
		_release_move()
	elif right.active and right.index == ev.index:
		right.active = false
		right.vec = Vector2.ZERO


func _start_stick(index: int, pos: Vector2) -> void:
	var half := _screen_size().x / 2.0
	var stick := left if pos.x < half else right
	if not stick.active:
		stick.active = true
		stick.index = index
		stick.origin = pos
		stick.vec = Vector2.ZERO
		stick.turn = ui.players_turn()
		stick.fired = false


## T-114: há algo para tocar no mundo aqui (infectado mirável ou objeto de interação)?
func has_tap_target(pos: Vector2) -> bool:
	if not ui.is_bound() or ui.in_turn() or ui.player.hp <= 0:
		return false
	var p := ui.screen_to_world(pos)
	# T-122: só pergunta (sem efeito); a luta abre ao soltar um toque curto (tap_explore).
	if ui.room.has_method(&"aim_target_at") and ui.room.aim_target_at(p, ui.PICK_TOUCH_PX) != null:
		return true
	return ui.room.has_method(&"interactable_at") and ui.room.interactable_at(p, ui.PICK_TOUCH_PX) != null


## T-114: o ponto está na margem de um botão (sem acertá-lo): botões, MENU e AGACHAR.
func near_button(pos: Vector2) -> bool:
	var size_v := _screen_size()
	var rects: Array = visible_buttons().values()
	if ui.is_bound() and not ui.is_dead():
		rects.append(SimpleCombat.menu_button_rect(size_v, ui.safe))
		if not ui.in_turn():
			rects.append(CrouchButton.button_rect(size_v, ui.safe))
	for r: Rect2 in rects:
		if r.grow(BUTTON_DEADZONE).has_point(pos):
			return true
	return false


func _on_drag(ev: InputEventScreenDrag) -> void:
	if tap.index == ev.index and ev.position.distance_to(tap.pos) > TAP_SLOP:
		tap.index = -1  # arrastou: era o joystick
		_start_stick(ev.index, tap.pos)
	for stick in [left, right]:
		if stick.active and stick.index == ev.index:
			var d: Vector2 = ev.position - stick.origin
			if d.length() > STICK_R:  # joystick flutuante: a base segue o dedo
				stick.origin = ev.position - d.normalized() * STICK_R
				d = ev.position - stick.origin
			stick.vec = d / STICK_R
	if right.active and right.vec.length() > 0.2:
		ui.aim_dir = right.vec.normalized()
	if right.active and not ui.in_turn():
		if right.vec.length() >= SHOOT_AT and not right.fired:
			right.fired = true
			ui.shoot_explore_dir(right.vec)
		elif right.vec.length() < SHOOT_AT * 0.8:
			right.fired = false


func _press(id: StringName) -> void:
	if id == &"inventory":
		ui.open_inventory()
	elif id == &"map":
		ui.open_map()
	elif id == &"weapon":
		ui.cycle_weapon()
	elif LoadoutUi.HEALS.has(id):
		ui.pick_item(id)
	elif id == &"heal":
		ui.heal_explore()
	elif ui.in_turn():
		ui.act(id)
	elif id == &"flashlight":
		ui.toggle_flashlight_explore()
	elif id == &"use":
		ui.interact_explore()


func _process(_delta: float) -> void:
	if ui == null or not ui.is_bound():
		return
	if not ui.touch_mode:
		if _driving:
			_release_move()
		return
	if ui.in_turn():
		_release_move()
		if left.active and left.turn and ui.players_turn() and ui.actions().has(&"retreat") and not ui.is_simple():
			ui.ghost_active = left.vec.length() >= RETREAT_MIN
			ui.ghost_offset = ui.input_to_world(left.vec.limit_length(1.0)) * ui.retreat_px()
		return
	if left.active and ui.player.hp > 0:
		var v: Vector2 = left.vec.limit_length(1.0)
		_set_action(&"move_left", maxf(0.0, -v.x))
		_set_action(&"move_right", maxf(0.0, v.x))
		_set_action(&"move_up", maxf(0.0, -v.y))
		_set_action(&"move_down", maxf(0.0, v.y))
		_set_action(&"run", 1.0 if v.length() >= RUN_AT else 0.0)
		_driving = true
	elif _driving:
		_release_move()


func _set_action(action: StringName, strength: float) -> void:
	if strength > 0.05:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _release_move() -> void:
	if not _driving:
		return
	for a in MOVE_ACTIONS:
		Input.action_release(a)
	Input.action_release(&"run")
	_driving = false


func _draw() -> void:
	if ui == null or not ui.is_bound() or not ui.touch_mode:
		return
	var acts := ui.actions()
	var buttons := visible_buttons()
	for id in buttons:
		_draw_button(id, buttons[id], acts)
	for stick in [left, right]:
		if stick.active:
			var o: Vector2 = stick.origin
			draw_circle(o, STICK_R, Color(0, 0, 0, 0.25))
			draw_arc(o, STICK_R, 0.0, TAU, 32, Color(1, 1, 1, 0.35), 1.0)
			var run: bool = stick == left and not ui.in_turn() and stick.vec.length() >= RUN_AT
			draw_arc(o, STICK_R * RUN_AT, 0.0, TAU, 32, Color(1, 1, 1, 0.12), 1.0)
			draw_circle(o + (stick.vec as Vector2).limit_length(1.0) * STICK_R, KNOB_R, Color(1, 0.75, 0.4, 0.75) if run else Color(1, 1, 1, 0.55))
	if ui.in_turn() and left.active and ui.ghost_active:
		PixelFont.draw_centered(self, left.origin.x, left.origin.y - STICK_R - 10, UiText.t("hint.ghost_touch"), Color(1, 1, 1, 0.8))


## Botão do simples: aceso, ou apagado com o motivo embaixo do rótulo.
func _draw_simple_button(id: StringName, r: Rect2) -> void:
	var down := pressed.values().has(id)
	var why := ui.simple_reason(id)
	var usable := why == ""
	var edge := BTN_EDGE if usable else BTN_DIM
	if id == &"attack" and usable:
		var t := ui.valid_target()
		if t and (ui.player.mag > 0 or ui.melee()):
			edge = CombatUiLogic.tier_color(ui.turn.hit_tier_for(t))
	draw_rect(r, Color(0.25, 0.22, 0.18, 0.8) if down and usable else (BTN_BG if usable else Color(0.03, 0.03, 0.04, 0.45)))
	draw_rect(r, edge, false, 2.0 if id == &"attack" else 1.0)
	var label := SimpleCombat.button_label(id, ui.player.mag, not ui.firearm())
	var cy := r.get_center().y
	var cx := r.get_center().x
	if usable:
		PixelFont.draw_centered(self, cx, cy - 5, label, BTN_TEXT)
	else:
		PixelFont.draw_centered(self, cx, cy - 8, label, BTN_DIM)
		PixelFont.draw_centered(self, cx, cy, why, Color(1.0, 0.6, 0.45, 0.8))


## Botões do T-026 (ARMA, CURA, curativo/kit): sempre acesos quando visíveis.
func _draw_extra_button(id: StringName, r: Rect2) -> void:
	var down := pressed.values().has(id)
	draw_rect(r, Color(0.25, 0.22, 0.18, 0.8) if down else BTN_BG)
	var p := ui.player
	if LoadoutUi.HEALS.has(id):
		draw_rect(r, Color(0.5, 0.92, 0.5, 0.85), false, 1.0)
		PixelFont.draw_centered(self, r.get_center().x, r.get_center().y - 5,
			LoadoutUi.heal_label(id, int(p.heal_amounts.get(id, 0)), p.item_count(id)), BTN_TEXT)
		return
	draw_rect(r, BTN_EDGE, false, 1.0)
	var label := UiText.t("act.%s" % id)
	var sub := LoadoutUi.weapon_fit_name(p.equipped, int(r.size.x) - 4) if id == &"weapon" else "X%d" % (p.bandages + p.medkits)
	PixelFont.draw_centered(self, r.get_center().x, r.get_center().y - 8, label, BTN_TEXT)
	PixelFont.draw_centered(self, r.get_center().x, r.get_center().y, sub, Color(BTN_TEXT, 0.7))


func _draw_button(id: StringName, r: Rect2, acts: Array) -> void:
	if id == &"inventory" or id == &"map":
		draw_rect(r, Color(0.25, 0.22, 0.18, 0.8) if pressed.values().has(id) else BTN_BG)
		draw_rect(r, BTN_EDGE, false, 1.0)
		PixelFont.draw_centered(self, r.get_center().x, r.get_center().y - 5, UiText.t("%s.button" % ("inv" if id == &"inventory" else "map")), BTN_TEXT)
		return
	if id == &"weapon" or id == &"heal" or LoadoutUi.HEALS.has(id):
		_draw_extra_button(id, r)
		return
	if ui.in_turn() and ui.is_simple():
		_draw_simple_button(id, r)
		return
	var down := pressed.values().has(id)
	var why := ui.turn_reason(id) if ui.in_turn() else ""
	var usable := (ui.in_turn() and why == "") or id == &"flashlight" or (id == &"use" and not ui.in_turn() and ui.can_interact())
	var edge := BTN_EDGE if usable else BTN_DIM
	if id == &"shoot" and usable:
		var t := ui.valid_target()
		if t:
			edge = CombatUiLogic.tier_color(ui.turn.hit_tier_for(t))
	elif id == &"flashlight" and ui.player.flashlight_on:
		edge = Color(1, 0.9, 0.55)
	draw_rect(r, Color(0.25, 0.22, 0.18, 0.8) if down and usable else (BTN_BG if usable else Color(0.03, 0.03, 0.04, 0.45)))
	draw_rect(r, edge, false, 2.0 if id == &"shoot" else 1.0)
	var label := CombatUiLogic.button_label(id, ui.melee())
	var col := BTN_TEXT if usable else BTN_DIM
	var cx := r.get_center().x
	var cy := r.get_center().y
	if ui.in_turn() and why != "":
		var lines := wrap_words(why, int(r.size.x) - 4)
		var y := cy - 5 - lines.size() * 4
		PixelFont.draw_centered(self, cx, y, label, col)
		for line in lines:
			y += 8
			PixelFont.draw_centered(self, cx, y, line, Color(1.0, 0.6, 0.45, 0.8))
		return
	if id == &"use" and not ui.in_turn() and not usable:  # T-058: USAR apagado com o motivo
		PixelFont.draw_centered(self, cx, cy - 8, label, col)
		PixelFont.draw_centered(self, cx, cy, use_reason(false), Color(1.0, 0.6, 0.45, 0.8))
		return
	var sub := CombatUiLogic.button_sub_label(id, acts) if ui.in_turn() else ""
	if sub != "" and sub != label:
		PixelFont.draw_centered(self, cx, cy - 8, label, col)
		PixelFont.draw_centered(self, cx, cy, sub, Color(col, 0.7))
	else:
		PixelFont.draw_centered(self, cx, cy - 5, label, col)


## Toque no objeto de interação (T-058): o alvo do USAR, se o toque caiu nele. Retorna se usou.
func tap_interactable(pos: Vector2) -> bool:
	if not ui.is_bound() or ui.in_turn() or not ui.room.has_method(&"interactable_at"):
		return false
	var n: Node2D = ui.room.interactable_at(ui.screen_to_world(pos), ui.PICK_TOUCH_PX)
	return n != null and ui.room.interact_with(n)


## Motivo embaixo do USAR na exploração: vazio com alvo; "NADA PERTO" sem.
static func use_reason(has_target: bool) -> String:
	return "" if has_target else UiText.t("hint.use_none")


## Quebra o texto em linhas de palavras que cabem em max_px (fonte pixel, escala 1).
static func wrap_words(text: String, max_px: int) -> PackedStringArray:
	var lines: PackedStringArray = []
	var line := ""
	for w in text.split(" ", false):
		var next := w if line == "" else line + " " + w
		if line != "" and PixelFont.measure(next) > max_px:
			lines.append(line)
			line = w
		else:
			line = next
	if line != "":
		lines.append(line)
	return lines
