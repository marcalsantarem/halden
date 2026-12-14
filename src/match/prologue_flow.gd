class_name PrologueFlow
extends CanvasLayer
## Fluxo do prólogo na CAMPANHA (T-062, decisão 36; roteiro 7.1–7.2):
## - Abertura (jogo novo, sem save): tela preta com a hora e as linhas de `abertura`
##   (prologo_pt_BR.json) aparecendo uma a uma; clique/toque/E pula; depois a fala `inicio`.
## - Dormir (cama, à noite): espera a fala `cama` fechar, escurece, vira dia, salva em arquivo
##   (save manual), mostra "12H", clareia e diz `acordar`.
## - Viagem (T-072, trilha com destino): espera a fala fechar, escurece e chama
##   world.travel(mapa, entrada) no escuro (a cena nova clareia na entrada, sem tela de fim).
## - Fim (trilha sem destino / "fim": o colchonete da igreja): espera a fala fechar, escurece,
##   T-112: tela "FIM DO ATO I" (ActEnd, música do título), marca o save (ActEnd.FLAG, sem apagar
##   o resto: vai para o Ato II) e volta ao menu.
## - T-077: porta (start_travel com DOOR_FADE_S): igual à viagem, com fade curto; a cena nova
##   clareia com start_fade_in("", DOOR_FADE_S).
## A sala (`world`) dá: is_reading(), show_line(key), set_phase(fase), save_game(), travel().
## Sem tela própria de input: enquanto escuro, come a entrada (o jogador fica travado).

signal opening_finished
signal woke_up
signal prologue_ended
## Escureceu e pediu a troca de mapa.
signal travel_started(map_id: String, entry: String)

const SAVE_PATH := "user://campanha.save"
const MENU_SCENE := "res://src/ui/menu.tscn"
const LAYER := 20  # acima da GameUi (10)

enum Step { IDLE, OPENING, OPENING_OUT, SLEEP_WAIT, SLEEP_OUT, NOON, FADE_IN, END_WAIT, END_OUT, END_SCREEN, TRAVEL_WAIT, TRAVEL_OUT, TRAVEL_DARK }

const HOUR_IN_S := 0.8
const FIRST_LINE_S := 1.2  # quando entra a 1ª linha
const LINE_GAP_S := 2.2  # entre uma linha e a próxima
const LINE_IN_S := 0.7
const OPENING_HOLD_S := 2.2  # depois de a última linha entrar
const FADE_S := 1.0
## T-077: fade curto da porta (ida e chegada).
const DOOR_FADE_S := 0.35
const NOON_S := 1.8
const END_MIN_S := 1.0  # antes disso o clique não fecha
const END_AUTO_S := 8.0

const BG := Color(0.0, 0.0, 0.0)
const TEXT := Color(0.92, 0.9, 0.82)
const DIM := Color(0.55, 0.55, 0.57)

var world: Node = null
var step := Step.IDLE
var t := 0.0
## Fala depois do FADE_IN (vazia: nenhuma).
var after_line := ""
var hour_text := ""
var opening_lines: Array[String] = []
## Testes: não troca de cena no fim.
var change_scene := true
var touch_mode := false
var travel_map := ""
var travel_entry := ""
## Duração do fade da viagem/clareamento em curso (FADE_S ou DOOR_FADE_S).
var fade := FADE_S

var _screen: Node2D


func _init() -> void:
	layer = LAYER
	name = "PrologueFlow"
	load_texts()


func _ready() -> void:
	touch_mode = DisplayServer.is_touchscreen_available()
	_screen = _Screen.new()
	_screen.flow = self
	add_child(_screen)


## `abertura` de prologo_pt_BR.json.
func load_texts(path := Interactions.TEXTS_PATH) -> void:
	path = UiText.localized_path(path)  # T-113: idioma atual
	var parsed: Variant = null
	if FileAccess.file_exists(path):
		parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	var ab: Dictionary = parsed.get("abertura", {}) if parsed is Dictionary else {}
	hour_text = String(ab.get("hora", ""))
	opening_lines.clear()
	for l in ab.get("linhas", []):
		opening_lines.append(String(l))


# --- Entradas do fluxo ---

func start_opening() -> void:
	_go(Step.OPENING)


## Só um clareamento (CONTINUAR do save), sem fala.
func start_fade_in(line := "", p_fade := FADE_S) -> void:
	after_line = line
	fade = p_fade
	_go(Step.FADE_IN)


func start_sleep() -> void:
	if step == Step.IDLE:
		_go(Step.SLEEP_WAIT)


func start_end() -> void:
	if step == Step.IDLE:
		_go(Step.END_WAIT)


func start_travel(map_id: String, entry: String, p_fade := FADE_S) -> void:
	if step == Step.IDLE:
		fade = p_fade
		travel_map = map_id
		travel_entry = entry
		_go(Step.TRAVEL_WAIT)


func is_idle() -> bool:
	return step == Step.IDLE


## Trava o jogador (qualquer passo fora do IDLE).
func locks_player() -> bool:
	return step != Step.IDLE


## Come a entrada (tela escura ou escurecendo); nas esperas a fala na tela é que trata.
func eats_input() -> bool:
	return step != Step.IDLE and step != Step.SLEEP_WAIT and step != Step.END_WAIT and step != Step.TRAVEL_WAIT


## Clique/toque/E: pula a abertura ou fecha o FIM.
func skip() -> void:
	if step == Step.OPENING:
		_go(Step.OPENING_OUT)
	elif step == Step.END_SCREEN and t >= END_MIN_S:
		_finish()


# --- Tempo ---

func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if step == Step.IDLE:
		return
	t += delta
	match step:
		Step.OPENING:
			if t >= opening_length():
				_go(Step.OPENING_OUT)
		Step.OPENING_OUT:
			if t >= FADE_S:
				_go(Step.IDLE)
				_say("inicio")
				opening_finished.emit()
		Step.SLEEP_WAIT:
			if not _reading():
				_go(Step.SLEEP_OUT)
		Step.SLEEP_OUT:
			if t >= FADE_S:
				if world:
					world.set_phase(&"dia")
					world.save_game()
				_go(Step.NOON)
		Step.NOON:
			if t >= NOON_S:
				after_line = "acordar"
				fade = FADE_S
				_go(Step.FADE_IN)
		Step.FADE_IN:
			if t >= fade:
				var line := after_line
				after_line = ""
				_go(Step.IDLE)
				if line != "":
					_say(line)
					woke_up.emit()
		Step.END_WAIT:
			if not _reading():
				_go(Step.END_OUT)
		Step.END_OUT:
			if t >= FADE_S:
				_go(Step.END_SCREEN)
				ActEnd.mark_done(save_file())
				UiSettings.set_music(ActEnd.MUSIC)
		Step.END_SCREEN:
			if t >= END_AUTO_S:
				_finish()
		Step.TRAVEL_WAIT:
			if not _reading():
				_go(Step.TRAVEL_OUT)
		Step.TRAVEL_OUT:
			if t >= fade:
				_go(Step.TRAVEL_DARK)  # fica no escuro até a cena nova
				if world and world.has_method(&"travel"):
					world.travel(travel_map, travel_entry)
				travel_started.emit(travel_map, travel_entry)
	if _screen:
		_screen.queue_redraw()


## Duração da abertura antes do clareamento.
func opening_length() -> float:
	return line_start(maxi(0, opening_lines.size() - 1)) + LINE_IN_S + OPENING_HOLD_S


func line_start(i: int) -> float:
	return FIRST_LINE_S + LINE_GAP_S * i


## Opacidade do preto agora (0–1).
func black_alpha() -> float:
	match step:
		Step.OPENING, Step.NOON, Step.END_SCREEN, Step.TRAVEL_DARK:
			return 1.0
		Step.OPENING_OUT:
			return clampf(1.0 - t / FADE_S, 0.0, 1.0)
		Step.FADE_IN:
			return clampf(1.0 - t / fade, 0.0, 1.0)
		Step.SLEEP_OUT, Step.END_OUT:
			return clampf(t / FADE_S, 0.0, 1.0)
		Step.TRAVEL_OUT:
			return clampf(t / fade, 0.0, 1.0)
	return 0.0


## Opacidade do texto da abertura: hora (i = -1) ou linha i.
func opening_text_alpha(i: int) -> float:
	var a := 0.0
	if step == Step.OPENING:
		var start := 0.0 if i < 0 else line_start(i)
		var dur := HOUR_IN_S if i < 0 else LINE_IN_S
		a = clampf((t - start) / dur, 0.0, 1.0)
	elif step == Step.OPENING_OUT:
		a = clampf(1.0 - t / (FADE_S * 0.5), 0.0, 1.0)
	return a


## "12H": entra e sai em 0,5 s.
func noon_alpha() -> float:
	if step != Step.NOON:
		return 0.0
	return clampf(minf(t, NOON_S - t) / 0.5, 0.0, 1.0)


func _go(s: Step) -> void:
	step = s
	t = 0.0
	if _screen:
		_screen.queue_redraw()


## Arquivo do save da sala (ou o padrão).
func save_file() -> String:
	return world.get(&"save_path") if world and world.get(&"save_path") != null else SAVE_PATH


func _reading() -> bool:
	return world != null and world.has_method(&"is_reading") and world.is_reading()


func _say(key: String) -> void:
	if world and world.has_method(&"show_line"):
		world.show_line(key)


func _finish() -> void:
	if step == Step.IDLE:
		return
	_go(Step.IDLE)
	prologue_ended.emit()
	if change_scene and is_inside_tree():
		get_tree().change_scene_to_file.call_deferred(MENU_SCENE)


# --- Entrada ---

func _input(event: InputEvent) -> void:
	if not eats_input():
		return
	if event is InputEventScreenTouch:
		touch_mode = true
	elif event is InputEventKey or (event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION):
		touch_mode = false
	if _is_skip(event):
		skip()
	get_viewport().set_input_as_handled()


static func _is_skip(event: InputEvent) -> bool:
	if event.is_echo():
		return false
	if event is InputEventScreenTouch:
		return event.pressed
	if event is InputEventMouseButton:
		return event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION
	return event.is_action_pressed(&"interact") or event.is_action_pressed(&"confirm") or event.is_action_pressed(&"ui_accept")


# --- Desenho ---

## A fonte pixel não tem travessão.
static func plain(s: String) -> String:
	return s.replace("—", "-").replace("–", "-")


func draw_on(ci: CanvasItem) -> void:
	var a := black_alpha()
	if a <= 0.0:
		return
	var s := ci.get_viewport_rect().size
	ci.draw_rect(Rect2(Vector2.ZERO, s), Color(BG, a))
	var cx := s.x / 2.0
	if step == Step.OPENING or step == Step.OPENING_OUT:
		var y := roundf(s.y * 0.3)
		PixelFont.draw_centered(ci, cx, y, plain(hour_text), Color(TEXT, opening_text_alpha(-1)), 2, false)
		y = roundf(s.y * 0.5)
		for i in opening_lines.size():
			PixelFont.draw_centered(ci, cx, y + i * 14.0, plain(opening_lines[i]), Color(TEXT, opening_text_alpha(i)), 1, false)
		if step == Step.OPENING and t >= FIRST_LINE_S:
			var hint := UiText.t("prologue.skip_touch" if touch_mode else "prologue.skip_pc")
			PixelFont.draw_centered(ci, cx, s.y - 16.0, hint, Color(DIM, 0.8), 1, false)
	elif step == Step.NOON:
		PixelFont.draw_centered(ci, cx, roundf(s.y / 2.0 - 10.0), UiText.t("prologue.noon"), Color(TEXT, noon_alpha()), 3, false)
	elif step == Step.END_SCREEN:
		ActEnd.draw(ci, s, Vector4.ZERO, 1.0, t, touch_mode)


class _Screen extends Node2D:
	var flow: PrologueFlow

	func _draw() -> void:
		flow.draw_on(self)
