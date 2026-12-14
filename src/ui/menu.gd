class_name MainMenu
extends Control
## Menu inicial (T-047, T-055): título ASHFORD e dois botões grandes, SALA DE TESTE (combate e
## sistemas) e CAMPANHA (o mundo do M3). Toque, clique, teclado (setas/WASD + Enter/Espaço) e
## controle (direcional + A). Sem a cena da campanha no projeto, o botão mostra EM BREVE e não
## faz nada.
## T-106: com save da campanha, um terceiro botão menor, REINICIAR SAVE, embaixo; pede
## confirmação (APAGAR O PROGRESSO? SIM / NÃO; NÃO de partida, Esc também nega) e apaga o
## arquivo do save (baú e estado do mundo vão nele). Sem save, o botão some.
## T-111: tela de título com fundo animado por script (céu, chuva, névoa, bairro com a igreja e
## relâmpago), música `musica_menu`; fileira de baixo com OPÇÕES, CRÉDITOS e REINICIAR SAVE.
## Teclado: esquerda/direita andam pelos botões, cima/baixo trocam de fileira; Esc volta das
## OPÇÕES e dos CRÉDITOS. Sons de UI via Audio.play_ui (UiSettings).
## T-112: CAMPANHA com o Ato I concluído (ActEnd.FLAG no save) não abre a partida: mostra a tela
## "FIM DO ATO I" com "ATO II EM BREVE"; qualquer toque, clique ou tecla volta (depois de ACT_END_MIN_S).

const SCENE_TEST_ROOM := "res://src/core/sala_teste.tscn"
const SCENE_CAMPAIGN := "res://src/core/campanha.tscn"
const OPTIONS: Array[StringName] = [&"test_room", &"campaign"]
const LABELS := {&"test_room": "menu.test_room", &"campaign": "menu.campaign"}
const SETTINGS := &"options"
const CREDITS := &"credits"
const SMALL_LABELS := {&"options": "menu.options", &"credits": "menu.credits", &"reset": "menu.reset"}
const SMALL_W := 104.0
const SMALL_GAP := 8.0
const MUSIC := &"musica_menu"
enum Screen { MAIN, OPTIONS, CREDITS, ACT_END }
const ACT_END_MIN_S := 0.6
const BG := Color(0.03, 0.03, 0.04)
const TEXT := Color(0.92, 0.9, 0.82)
const DIM := Color(0.55, 0.55, 0.57)
const TITLE_COLOR := Color(0.78, 0.16, 0.14)
const BTN_MAX := Vector2(150, 52)
const BTN_GAP := 16.0
const SIDE_PAD := 12.0
const SOON_FLASH_S := 1.2
const RESET := &"reset"
const RESET_W := 150.0
const RESET_H := 26.0
const ASK_W := 220.0
const ASK_H := 96.0
const YES := &"yes"
const NO := &"no"

var campaign_scene := SCENE_CAMPAIGN  # trocável nos testes
var selected := 0
var pending_scene := ""  # cena pedida (troca adiada)
var safe := Vector4.ZERO
var touch_mode := false
var soon_t := 0.0
var _last_win := Vector2.ZERO
var save_path := PrologueFlow.SAVE_PATH  # trocável nos testes
var has_save := false
var act_done := false  # T-112: save com o Ato I concluído
var act_end_t := 0.0
var confirming := false
var confirm_yes := false  # foco na confirmação (NÃO de partida)
var size_override := Vector2.ZERO  # testes fora da árvore
var screen := Screen.MAIN
var settings_menu := OptionsMenu.new()
var _t := 0.0

@onready var rotate_overlay: Control = get_node_or_null(^"Rotate")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_mode = DisplayServer.is_touchscreen_available()
	UiSettings.apply()
	refresh_save()
	get_tree().paused = false
	UiSettings.set_music(MUSIC)
	_on_resize()


func _process(delta: float) -> void:
	soon_t = maxf(0.0, soon_t - delta)
	_t += delta
	act_end_t += delta
	if Vector2(get_tree().root.size) != _last_win:
		_on_resize()
	queue_redraw()


func campaign_available() -> bool:
	return ResourceLoader.exists(campaign_scene)


## Relê se há save da campanha (mesma regra do CONTINUAR da campanha).
func refresh_save() -> void:
	has_save = CampaignWorld.has_save(save_path)
	act_done = has_save and ActEnd.is_done(save_path)
	selected = mini(selected, options().size() - 1)


## Botões do menu na ordem do teclado: os dois grandes, OPÇÕES, CRÉDITOS e REINICIAR SAVE (só com save).
func options() -> Array[StringName]:
	var out := OPTIONS.duplicate()
	out.append_array(small_options())
	return out


func small_options() -> Array[StringName]:
	var out: Array[StringName] = [SETTINGS, CREDITS]
	if has_save:
		out.append(RESET)
	return out


func scene_for(option: StringName) -> String:
	if option == &"test_room":
		return SCENE_TEST_ROOM
	if option == &"campaign" and campaign_available():
		return campaign_scene
	return ""


## Escolhe a opção: troca de cena (adiada). Campanha ausente: pisca EM BREVE e fica.
func choose(option: StringName) -> bool:
	if pending_scene != "":
		return false
	if option == RESET:
		if has_save:
			UiSettings.play_ui(&"ui_confirmar")
			confirming = true
			confirm_yes = false
		return false
	if option == SETTINGS:
		UiSettings.play_ui(&"ui_confirmar")
		settings_menu.open()
		screen = Screen.OPTIONS
		return false
	if option == CREDITS:
		UiSettings.play_ui(&"ui_confirmar")
		screen = Screen.CREDITS
		return false
	if option == &"campaign" and act_done:
		UiSettings.play_ui(&"ui_confirmar")
		screen = Screen.ACT_END
		act_end_t = 0.0
		return false
	var path := scene_for(option)
	if path == "":
		UiSettings.play_ui(&"ui_voltar")
		soon_t = SOON_FLASH_S
		return false
	UiSettings.play_ui(&"ui_confirmar")
	pending_scene = path
	if is_inside_tree():
		UiSettings.set_music(&"")  # a partida escolhe a trilha dela
		get_tree().change_scene_to_file.call_deferred(path)
	return true


func move_selection(step: int) -> void:
	selected = posmod(selected + step, options().size())
	UiSettings.play_ui(&"ui_mover")


## Cima/baixo: troca entre a fileira dos botões grandes e a de baixo, na coluna mais perto.
func move_row(step: int) -> void:
	var opts := options()
	var cur := opts[clampi(selected, 0, opts.size() - 1)]
	var top := OPTIONS.has(cur)
	if (step > 0) != top:
		return  # já está na fileira pedida (sem dar a volta)
	var rects := button_rects(_size(), safe, has_save)
	var x := (rects[cur] as Rect2).get_center().x
	var row: Array[StringName] = small_options() if top else OPTIONS
	var best := row[0]
	for o in row:
		if absf((rects[o] as Rect2).get_center().x - x) < absf((rects[best] as Rect2).get_center().x - x):
			best = o
	selected = opts.find(best)
	UiSettings.play_ui(&"ui_mover")


## Volta das OPÇÕES/CRÉDITOS/FIM DO ATO I para o título.
func back_to_main() -> void:
	if screen == Screen.MAIN:
		return
	if screen == Screen.ACT_END and act_end_t < ACT_END_MIN_S:
		return
	screen = Screen.MAIN
	UiSettings.play_ui(&"ui_voltar")


## Resposta da confirmação: SIM apaga o save (mesma função do fim do prólogo) e o menu se
## atualiza; NÃO só fecha. Retorna se apagou.
func answer_reset(yes: bool) -> bool:
	if not confirming:
		return false
	confirming = false
	if not yes:
		return false
	SaveState.delete_file(save_path)
	refresh_save()
	selected = OPTIONS.find(&"campaign")
	UiSettings.play_ui(&"ui_confirmar")
	return true


## Retângulos dos botões (px da tela), lado a lado e centralizados dentro da área segura; embaixo,
## a fileira menor (OPÇÕES, CRÉDITOS e, com save, REINICIAR SAVE).
static func button_rects(size: Vector2, p_safe := Vector4.ZERO, with_reset := true) -> Dictionary:
	var left := p_safe.x + SIDE_PAD
	var right := size.x - p_safe.z - SIDE_PAD
	var top := p_safe.y
	var bottom := size.y - p_safe.w
	var w := minf(BTN_MAX.x, (right - left - BTN_GAP) / 2.0)
	var h := minf(BTN_MAX.y, (bottom - top) * 0.3)
	var cx := (left + right) / 2.0
	var y := roundf(top + (bottom - top) * 0.52 - h / 2.0)
	var ry := roundf(y + h + (bottom - y - h - RESET_H - 20.0) / 2.0)  # entre os botões e a dica
	var out := {
		&"test_room": Rect2(roundf(cx - BTN_GAP / 2.0 - w), y, roundf(w), roundf(h)),
		&"campaign": Rect2(roundf(cx + BTN_GAP / 2.0), y, roundf(w), roundf(h)),
	}
	var small: Array[StringName] = [SETTINGS, CREDITS]
	if with_reset:
		small.append(RESET)
	var n := small.size()
	var sw := minf(SMALL_W, (right - left - (n - 1) * SMALL_GAP) / n)
	var x0 := cx - (n * sw + (n - 1) * SMALL_GAP) / 2.0
	for i in n:
		out[small[i]] = Rect2(roundf(x0 + i * (sw + SMALL_GAP)), ry, roundf(sw), RESET_H)
	return out


## Caixa da confirmação e os botões SIM (esquerda) / NÃO (direita), centrados na área segura.
static func confirm_rects(size: Vector2, p_safe := Vector4.ZERO) -> Dictionary:
	var left := p_safe.x + SIDE_PAD
	var right := size.x - p_safe.z - SIDE_PAD
	var top := p_safe.y
	var bottom := size.y - p_safe.w
	var bw := minf(ASK_W, right - left)
	var bh := minf(ASK_H, bottom - top - 8.0)
	var box := Rect2(roundf((left + right - bw) / 2.0), roundf((top + bottom - bh) / 2.0), roundf(bw), roundf(bh))
	var w := minf(80.0, (box.size.x - 3.0 * BTN_GAP) / 2.0)
	var h := 32.0
	var y := box.end.y - h - 10.0
	var cx := box.get_center().x
	return {
		&"box": box,
		YES: Rect2(roundf(cx - BTN_GAP / 2.0 - w), y, roundf(w), h),
		NO: Rect2(roundf(cx + BTN_GAP / 2.0), y, roundf(w), h),
	}


func option_at(pos: Vector2) -> StringName:
	var rects := button_rects(_size(), safe, has_save)
	for o in options():
		if (rects[o] as Rect2).grow(2).has_point(pos):
			return o
	return &""


func confirm_at(pos: Vector2) -> StringName:
	var rects := confirm_rects(_size(), safe)
	for o in [YES, NO]:
		if (rects[o] as Rect2).grow(2).has_point(pos):
			return o
	return &""


## Toque/clique no ponto: escolhe o botão tocado. Retorna se acertou um botão.
func press_at(pos: Vector2) -> bool:
	if screen == Screen.OPTIONS:
		settings_menu.press_at(pos, _size(), safe)
		if settings_menu.closed:
			screen = Screen.MAIN
		return true
	if screen == Screen.CREDITS or screen == Screen.ACT_END:
		back_to_main()
		return true
	if confirming:
		var c := confirm_at(pos)
		if c == &"":
			return true  # toque fora da caixa não faz nada, mas é do menu
		answer_reset(c == YES)
		return true
	var o := option_at(pos)
	if o == &"":
		return false
	selected = options().find(o)
	choose(o)
	return true


func _unhandled_input(event: InputEvent) -> void:
	if rotate_overlay and rotate_overlay.visible:
		return
	var handled := true
	if event is InputEventScreenTouch:
		touch_mode = true
		handled = event.pressed and press_at(event.position)
	elif event is InputEventMouseButton:
		handled = event.pressed and event.button_index == MOUSE_BUTTON_LEFT and press_at(event.position)
	elif event is InputEventMouseMotion:
		if screen == Screen.OPTIONS:
			settings_menu.hover(event.position, _size(), safe)
		elif screen == Screen.CREDITS or screen == Screen.ACT_END:
			pass
		elif confirming:
			var c := confirm_at(event.position)
			if c != &"":
				confirm_yes = c == YES
		else:
			var o := option_at(event.position)
			if o != &"" and options().find(o) != selected:
				selected = options().find(o)
				UiSettings.play_ui(&"ui_mover")
		handled = false
	elif screen == Screen.OPTIONS:
		touch_mode = false
		handled = settings_menu.key(event)
		if settings_menu.closed:
			screen = Screen.MAIN
	elif event.is_echo():
		handled = false
	elif screen == Screen.CREDITS or screen == Screen.ACT_END:
		touch_mode = false
		handled = event.is_pressed() and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction)
		if handled:
			back_to_main()
	elif confirming:
		handled = _confirm_key(event)
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"move_left"):
		touch_mode = false
		move_selection(-1)
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"move_right"):
		touch_mode = false
		move_selection(1)
	elif event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"move_up"):
		touch_mode = false
		move_row(-1)
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"move_down"):
		touch_mode = false
		move_row(1)
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"confirm") \
			or event.is_action_pressed(&"interact"):
		touch_mode = false
		choose(options()[selected])
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


## Teclado/controle na confirmação: esquerda/direita trocam SIM/NÃO, Enter responde, Esc nega.
func _confirm_key(event: InputEvent) -> bool:
	touch_mode = false
	if event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"move_left") \
			or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"move_right"):
		confirm_yes = not confirm_yes
		UiSettings.play_ui(&"ui_mover")
	elif event.is_action_pressed(&"ui_cancel"):
		UiSettings.play_ui(&"ui_voltar")
		answer_reset(false)
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"confirm") \
			or event.is_action_pressed(&"interact"):
		answer_reset(confirm_yes)
	else:
		return false
	return true


func _on_resize() -> void:
	var win := Vector2(get_tree().root.size)
	_last_win = win
	var vp := _size()
	var sr := Rect2(DisplayServer.get_display_safe_area())
	var inside := sr.position.x >= 0 and sr.position.y >= 0 and sr.end.x <= win.x + 1 and sr.end.y <= win.y + 1
	safe = CombatUiLogic.safe_margins(win, sr, vp) if inside else Vector4.ZERO
	if rotate_overlay:
		rotate_overlay.visible = CombatUiLogic.needs_rotation(win)


func _size() -> Vector2:
	if size_override != Vector2.ZERO:
		return size_override
	return get_viewport_rect().size if is_inside_tree() else Vector2(384, 216)


func _draw() -> void:
	var s := _size()
	TitleBackground.draw(self, s, _t)
	var cx := (safe.x + s.x - safe.z) / 2.0
	var rects := button_rects(s, safe, has_save)
	if screen == Screen.OPTIONS:
		settings_menu.draw(self, s, safe, touch_mode)
		return
	if screen == Screen.CREDITS:
		Credits.draw(self, s, safe, touch_mode, _t)
		return
	if screen == Screen.ACT_END:
		ActEnd.draw(self, s, safe, 0.9, act_end_t, touch_mode, true)  # o fundo do título aparece de leve
		return
	var title_y := maxf(safe.y + 8.0, (rects[OPTIONS[0]] as Rect2).position.y - 58.0)
	_draw_title(cx, title_y)
	var opts := options()
	for i in opts.size():
		_draw_button(opts[i], rects[opts[i]], i == selected and not touch_mode and not confirming)
	var hint := UiText.t("menu.hint_touch") if touch_mode else UiText.t("menu.hint_pc")
	PixelFont.draw_centered(self, cx, s.y - safe.w - 14.0, hint, DIM)
	if confirming:
		_draw_confirm(s)


## Nome do jogo em escala 4 com sombra vermelha escura que "pinga" devagar e o subtítulo.
func _draw_title(cx: float, y: float) -> void:
	var title := UiText.t("menu.title")
	var w := PixelFont.measure(title, 4)
	var x0 := roundf(cx - w / 2.0)
	for i in title.length():  # gotas: uma por letra, em tempos diferentes
		var ph := fmod(_t * 0.35 + i * 0.37, 1.0)
		var drip := roundf(ph * 10.0)
		if drip > 1.0:
			draw_rect(Rect2(x0 + i * PixelFont.ADVANCE * 4 + 4 + (i * 5) % 6, y + PixelFont.TOP * 4 + 20, 2, drip), Color(TITLE_COLOR.darkened(0.45), 1.0 - ph))
	PixelFont.draw_centered(self, cx + 2, y + 2, title, Color(0.2, 0.02, 0.02, 0.9), 4, false)
	PixelFont.draw_centered(self, cx, y, title, TITLE_COLOR, 4)
	PixelFont.draw_centered(self, cx, y + PixelFont.LINE_H * 4 + 1, UiText.t("menu.subtitle"), Color(TEXT, 0.7))


func _draw_confirm(s: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, s), Color(BG, 0.85))
	var r := confirm_rects(s, safe)
	var box: Rect2 = r[&"box"]
	draw_rect(box, Color(0.07, 0.07, 0.08))
	draw_rect(box, TITLE_COLOR, false, 1.0)
	var cx := box.get_center().x
	var ask := UiText.t("menu.reset_ask")
	var sc := 2 if PixelFont.measure(ask, 2) <= box.size.x - 12.0 else 1
	PixelFont.draw_centered(self, cx, box.position.y + 10.0, ask, TEXT, sc)
	PixelFont.draw_centered(self, cx, box.position.y + 14.0 + PixelFont.LINE_H * sc, UiText.t("menu.reset_sub"), DIM)
	for o in [YES, NO]:
		var b: Rect2 = r[o]
		var focused: bool = (o == YES) == confirm_yes and not touch_mode
		draw_rect(b, Color(0.12, 0.11, 0.1) if focused else Color(0.07, 0.07, 0.08))
		draw_rect(b, TEXT if focused else Color(TEXT, 0.55), false, 2.0 if focused else 1.0)
		var label := UiText.t("menu.yes" if o == YES else "menu.no")
		PixelFont.draw_centered(self, b.get_center().x, b.get_center().y - 9.0, label, TEXT, 2)


func _draw_button(option: StringName, r: Rect2, focused: bool) -> void:
	if SMALL_LABELS.has(option):
		var edge := TITLE_COLOR if option == RESET else TEXT
		draw_rect(r, Color(0.12, 0.11, 0.1) if focused else Color(0.07, 0.07, 0.08))
		draw_rect(r, edge if focused else Color(edge, 0.55), false, 2.0 if focused else 1.0)
		PixelFont.draw_centered(self, r.get_center().x, r.get_center().y - 4.5, UiText.t(SMALL_LABELS[option]), TEXT)
		return
	var on := scene_for(option) != ""
	draw_rect(r, Color(0.12, 0.11, 0.1) if focused else Color(0.07, 0.07, 0.08))
	var edge := TEXT if focused else Color(TEXT, 0.55)
	draw_rect(r, edge if on else Color(DIM, 0.6), false, 2.0 if focused else 1.0)
	var label := UiText.t(LABELS[option])
	var color := TEXT if on else DIM
	var cx := r.get_center().x
	var sc := 2 if PixelFont.measure(label, 2) <= r.size.x - 8.0 else 1  # tela estreita: menor
	if on:
		PixelFont.draw_centered(self, cx, r.get_center().y - 4.5 * sc, label, color, sc)
		return
	PixelFont.draw_centered(self, cx, r.get_center().y - 13.0, label, color, sc)
	var soon_color := TEXT if soon_t > 0.0 and int(soon_t * 6.0) % 2 == 0 else DIM
	PixelFont.draw_centered(self, cx, r.get_center().y + 4.0, UiText.t("menu.soon"), soon_color)
