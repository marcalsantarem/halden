extends "res://tests/test_case.gd"
## GameUi ligada a um TurnController real e a uma sala dublê: as entradas viram as ações certas.


## Sala dublê: mundo com luz, sem paredes; expõe turn e player como a sala de teste.
class FakeRoom extends RefCounted:
	var turn: TurnController
	var player: Player
	var infected: Array = []
	var lit := true
	var restarts := 0

	func restart() -> void:
		restarts += 1

	func has_los(_a: Vector2, _b: Vector2) -> bool:
		return true

	func is_lit(_p: Vector2) -> bool:
		return lit

	func player_lit() -> bool:
		return lit

	func emit_noise(origin: Vector2, radius: float, source: Node) -> void:
		for e in infected:
			if is_instance_valid(e) and e != source:
				e.hear(origin, radius, source)

	func move_actor(_a: Node2D, to: Vector2) -> Vector2:
		return to

	func infected_list() -> Array:
		return infected.filter(func(e): return is_instance_valid(e) and e.hp > 0)

	func infected_at(point: Vector2, pick_px := 12.0) -> Node2D:
		for e in infected_list():
			if e.global_position.distance_to(point) <= pick_px:
				return e
		return null

	func set_frozen(f: bool) -> void:
		for e in infected_list():
			e.in_turn = f


var data := CombatData.load_default()
var room := FakeRoom.new()
var ui: GameUi
var nodes: Array = []


func _setup() -> void:
	var p := Player.new()
	p._ready()
	p.setup(data)
	room.player = p
	var tc := TurnController.new()
	tc.animate = false
	tc.rng.seed = 3
	tc.setup(room, p, data)
	tc.mode = TurnController.MODE_CLASSIC  # estes testes são do modo clássico; o simples está em test_simple_combat_ui
	room.turn = tc
	ui = GameUi.new()
	ui.bind(room)
	nodes.append_array([p, tc, ui])


func _enemy(kind: StringName, pos: Vector2) -> Infected:
	var e := Infected.new()
	e.kind = kind
	e.position = pos
	e._ready()
	e.setup(data["enemies"][String(kind)])
	room.infected.append(e)
	nodes.append(e)
	return e


func _teardown() -> void:
	for n in nodes:
		if is_instance_valid(n):
			n.free()
	nodes.clear()
	room.infected.clear()


func test_start_selects_nearest_and_shows_kind() -> void:
	_setup()
	var far := _enemy(&"common", Vector2(150, 0))
	var near := _enemy(&"common", Vector2(80, 0))
	room.turn.start(&"contact", [far, near])
	assert_eq(ui.valid_target(), near, "alvo inicial: o mais perto")
	assert_eq(ui.start_kind, &"contact")
	assert_true(ui.start_t > 0.0)
	ui.cycle_target()
	assert_eq(ui.valid_target(), far, "Tab alterna")
	_teardown()


func test_shoot_button_uses_selected_target() -> void:
	_setup()
	var a := _enemy(&"common", Vector2(80, 0))
	var b := _enemy(&"common", Vector2(0, 90))
	room.turn.start(&"contact", [a, b])
	ui.select(b)
	var mag := room.player.mag
	ui.act(&"shoot")
	assert_eq(room.player.mag, mag - 1, "atirou")
	assert_true(b.shot_by_player, "no alvo escolhido")
	assert_false(a.shot_by_player)
	assert_false(ui.messages.visible_text().is_empty(), "mensagem do resultado")
	_teardown()


func test_auto_reload_shows_reloading() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(80, 0))
	room.turn.start(&"contact", [e])
	ui.select(e)
	room.player.mag = 0
	room.player.reserve = 6
	ui.act(&"shoot")
	assert_true(room.player.mag > 0, "recarregou")
	assert_true(ui.messages.visible_text().contains(UiText.t("msg.auto_reload")), ui.messages.visible_text())
	_teardown()


func test_explore_reload_shows_reloading() -> void:
	_setup()
	ui._explore_shot_message(&"reload")
	assert_true(ui.messages.visible_text().contains(UiText.t("msg.auto_reload")))
	_teardown()


func test_unavailable_action_does_nothing() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(80, 0))
	room.turn.start(&"contact", [e])
	var round_before := room.turn.round_num
	ui.act(&"reload")  # tambor cheio
	assert_eq(room.turn.round_num, round_before, "não gastou a rodada")
	assert_true(ui.messages.visible_text().contains(UiText.t("act.reload")))
	_teardown()


func test_use_pushes_near_enemy() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(30, 0))
	room.turn.start(&"contact", [e])
	ui.act(&"use")
	assert_true(e.global_position.x > 30.0, "afastou")
	_teardown()


func test_retreat_from_ghost() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(150, 0))
	room.turn.start(&"contact", [e])
	ui.confirm_retreat(Vector2(-200, 0))
	assert_eq(room.player.global_position, Vector2(-48, 0), "recua até 48 px na direção do fantasma")
	assert_false(ui.ghost_active)
	_teardown()


func test_flashlight_turns_off_then_on_at_target() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(0, 80))
	room.turn.start(&"contact", [e])
	assert_true(room.player.flashlight_on)
	ui.act(&"flashlight")
	assert_false(room.player.flashlight_on, "acesa: apaga")
	ui.act(&"flashlight")
	assert_true(room.player.flashlight_on, "apagada: acende no alvo")
	assert_true(absf(room.player.aim_angle - PI / 2.0) < 0.01, "apontada para o alvo")
	_teardown()


func test_reinforcement_warning() -> void:
	_setup()
	var a := _enemy(&"common", Vector2(80, 0))
	room.turn.start(&"contact", [a])
	var b := _enemy(&"common", Vector2(-150, 0))
	room.turn.participants.append(b)  # entrou na luta pelo barulho
	ui._on_turn_changed(&"player")
	assert_true(ui.reinforce_t > 0.0, "avisa reforço")
	_teardown()


func test_intent_only_when_lit() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(80, 0))
	room.turn.start(&"contact", [e])
	assert_eq(ui.intent_of(e), &"advance", "iluminado: mostra a intenção")
	room.lit = false
	assert_eq(ui.intent_of(e), &"", "no escuro: sem ícone")
	_teardown()


func test_end_clears_target_and_shows_result() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(80, 0))
	room.turn.start(&"contact", [e])
	ui.act(&"flee")
	assert_false(room.turn.active)
	assert_eq(ui.valid_target(), null)
	ui.messages.tick(5.0)
	assert_eq(ui.messages.visible_text(), CombatUiLogic.end_text(&"fled"))
	_teardown()


func test_item_keys_choose_item() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(190, 0))
	room.turn.start(&"contact", [e])
	room.player.hp = 10
	ui.act(&"item", Vector2.ZERO, &"medkit")
	assert_eq(room.player.medkits, 0, "2: kit médico")
	assert_eq(room.player.hp, 85)
	var b := room.player.bandages
	ui.act(&"item", Vector2.ZERO, &"flare")
	assert_eq(room.player.bandages, b, "3: sem sinalizador, nada")
	ui.act(&"item")
	assert_eq(room.player.bandages, b - 1, "Q: curativo")
	_teardown()


func test_intent_comes_from_turn_controller() -> void:
	_setup()
	var e := _enemy(&"common", Vector2(30, 0))
	room.turn.start(&"contact", [e])
	assert_eq(ui.intent_of(e), room.turn.intent_for(e).action)
	assert_eq(ui.intent_of(e), &"grab")
	_teardown()


func test_touch_aims_player_from_outside() -> void:
	_setup()
	ui.touch_mode = true
	ui.aim_dir = Vector2.DOWN
	ui._physics_process(0.016)
	assert_true(room.player.external_aim)
	assert_true(is_equal_approx(room.player.aim_angle, PI / 2.0), "segue o joystick")
	ui.touch_mode = false
	ui._physics_process(0.016)
	assert_false(room.player.external_aim, "PC: volta ao mouse")
	_teardown()


func test_use_lights_only_with_something_near() -> void:
	_setup()
	assert_false(ui.can_interact(), "sala sem interação")
	assert_false(ui.interact_explore())
	_teardown()


## F1 (T-039): o reinício é adiado, para quem chamou ainda marcar o evento com a GameUi na árvore.
func test_restart_is_deferred() -> void:
	_setup()
	room.player.hp = 0
	ui.restart()
	assert_eq(room.restarts, 0, "não recarrega a cena dentro do tratamento da entrada")
	assert_true(ui.is_dead())
	_teardown()


## T-040: a linha de teclas do turno só aparece nos primeiros encontros.
func test_turn_hints_only_first_fights() -> void:
	_setup()
	assert_true(ui.show_turn_hints())
	for i in GameUi.TURN_HINT_FIGHTS:
		var e := _enemy(&"common", Vector2(80, 0))
		room.turn.start(&"contact", [e])
		assert_true(ui.show_turn_hints(), "encontro %d mostra" % (i + 1))
		room.turn.abort()
	var last := _enemy(&"common", Vector2(80, 0))
	room.turn.start(&"contact", [last])
	assert_false(ui.show_turn_hints(), "depois some")
	_teardown()


## H4 (M3): arma branca com o infectado a Médio: a mensagem diz o motivo, não só "AGORA NÃO".
func test_melee_far_message_has_reason() -> void:
	_setup()
	room.player.equip(&"knife")
	var e := _enemy(&"common", Vector2(60, 0))
	room.turn.start(&"contact", [e])
	ui.select(e)
	assert_eq(ui.turn_reason_id(&"shoot"), &"far")
	ui.act(&"shoot")
	assert_true(ui.messages.visible_text().contains(UiText.t("reason.far")), ui.messages.visible_text())
	assert_eq(ui.turn_reason_id(&"use"), &"nobody_near", "empurrar sem ninguém a Perto")
	_teardown()


## H4: no toque, ATIRAR/ATACAR e USAR ficam na tela mesmo indisponíveis.
func test_touch_keeps_attack_with_reason() -> void:
	_setup()
	room.player.equip(&"knife")
	var e := _enemy(&"common", Vector2(60, 0))
	room.turn.start(&"contact", [e])
	var touch: GDScript = load("res://src/ui/touch_controls.gd")
	var always: Array = touch.ALWAYS_TURN_BUTTONS
	assert_true(always.has(&"shoot") and always.has(&"use"), "não somem")
	assert_true(ui.turn_reason(&"shoot") != "", "mostra o motivo")
	var lines: PackedStringArray = touch.wrap_words(UiText.t("reason.far"), CombatUiLogic.BTN_W - 4)
	for line in lines:
		assert_true(PixelFont.measure(line) <= CombatUiLogic.BTN_W - 4, "motivo cabe: " + line)
	_teardown()


## H3: a guarda do 1º clique começa desligada (a partida vem do menu, que já deu foco).
func test_first_click_not_swallowed() -> void:
	_setup()
	assert_false(ui.focus_guard)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	assert_false(ui.consume_focus_click(click))
	_teardown()


## H6: cura e golpe seguidos no jogador não caem no mesmo ponto.
func test_popups_do_not_overlap() -> void:
	_setup()
	ui.add_popup(room.player, "+15", GameUi.HEAL_COLOR, true)
	ui.add_popup(room.player, "-15", CombatUiLogic.BAD_COLOR)
	assert_eq(ui.popups.size(), 2)
	var a: Dictionary = ui.popups[0]
	var b: Dictionary = ui.popups[1]
	assert_true(a.slot != b.slot or a.side != b.side, "lugares diferentes")
	_teardown()


## I1 (T-080): a troca de mapa tira o TouchControls da árvore com o dedo no joystick; as ações
## de andar (globais) têm que soltar, senão o jogador anda sozinho no mapa novo.
func test_touch_releases_move_on_exit_tree() -> void:
	_setup()
	var touch: Control = load("res://src/ui/touch_controls.gd").new()
	touch.ui = ui  # no runner (_initialize) a árvore ainda não roda: chama o _exit_tree direto
	ui.touch_mode = true
	touch.left.active = true
	touch.left.index = 0
	touch.left.vec = Vector2(1, 0)
	touch._process(0.016)
	assert_true(Input.is_action_pressed(&"move_right"), "joystick aperta andar")
	assert_true(Input.is_action_pressed(&"run"), "borda corre")
	touch._exit_tree()
	assert_false(Input.is_action_pressed(&"move_right"), "soltou andar ao sair da árvore")
	assert_false(Input.is_action_pressed(&"run"), "soltou correr")
	assert_false(touch.left.active, "toque antigo esquecido")
	touch.free()
	ui.touch_mode = false
	_teardown()


## I4 (T-080): a dica só lista o que vale; sem arma, nada de atirar/mirar/trocar.
func test_explore_hint_only_valid_controls() -> void:
	_setup()
	var hud: GDScript = load("res://src/ui/hud_view.gd")
	var full: PackedStringArray = hud.explore_hint_tokens(ui, false)
	assert_true(full.has(UiText.t("hud.hint_pc.shoot")), "com pistola: atira")
	assert_true(full.has(UiText.t("hud.hint_pc.weapon")), "pistola e faca: troca")
	assert_false(full.has(UiText.t("hud.hint_pc.use")), "sala sem interação: sem USAR")
	room.player.weapons.clear()
	room.player.equipped = &""
	room.player.bandages = 0
	room.player.medkits = 0
	var bare: PackedStringArray = hud.explore_hint_tokens(ui, false)
	for k in ["shoot", "aim", "weapon", "heal"]:
		assert_false(bare.has(UiText.t("hud.hint_pc." + k)), "sem arma/cura: sem " + k)
	assert_true(bare.has(UiText.t("hud.hint_pc.move")))
	var t: PackedStringArray = hud.explore_hint_tokens(ui, true)
	assert_eq(t.size(), 1, "toque sem arma: só andar")
	_teardown()


## I3 (T-080): ordinais têm desenho próprio (não viram "?").
func test_pixel_font_ordinals() -> void:
	for ch in ["º", "ª"]:
		assert_true(PixelFont.has_glyph(ch), ch)
		assert_true(PixelFont.glyph_rects(ch) != PixelFont.glyph_rects("?"), ch)
