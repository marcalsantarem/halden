extends "res://tests/test_case.gd"
## T-111: título (OPÇÕES, CRÉDITOS), tela de OPÇÕES, PAUSA e ajustes da interface (UiSettings).

const TMP_CFG := "user://test_t111_ajustes.cfg"
const SIZES := [Vector2(384, 216), Vector2(468, 216), Vector2(320, 216)]
const SAFES := [Vector4.ZERO, Vector4(24, 0, 24, 11)]

const ReadingView := preload("res://src/ui/reading_view.gd")
const HudView := preload("res://src/ui/hud_view.gd")

var _old_path := ""
var _old_large := false


class FakeUi extends RefCounted:
	var resumed := 0
	var to_menu := 0
	var pause: PauseMenu

	func resume() -> void:
		resumed += 1
		pause.close()

	func go_to_menu() -> void:
		to_menu += 1


## Guarda o arquivo de ajustes real: os testes não podem mexer nos ajustes do jogador.
const REAL_CFG := "user://ajustes.cfg"
var _real_backup: Variant = null


func _begin() -> void:
	_real_backup = FileAccess.get_file_as_bytes(REAL_CFG) if FileAccess.file_exists(REAL_CFG) else null
	_old_path = Settings.path
	_old_large = UiSettings.large_text
	Settings.path = TMP_CFG
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_CFG))
	Settings.reload()


func _end() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_CFG))
	if _real_backup == null:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(REAL_CFG))
	else:
		var f := FileAccess.open(REAL_CFG, FileAccess.WRITE)
		f.store_buffer(_real_backup)
		f.close()
	Settings.path = _old_path
	Settings.reload()
	UiSettings.large_text = _old_large
	UiText.load_locale(UiText.DEFAULT_LOCALE)


func _key(action: StringName) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	return e


# --- UiSettings ---

func test_text_size_persists() -> void:
	_begin()
	UiSettings.apply()
	assert_false(UiSettings.large_text, "normal de partida")
	assert_eq(UiSettings.text_scale(), 1)
	UiSettings.set_large_text(true)
	assert_eq(UiSettings.text_scale(), 2)
	assert_eq(Settings.get_value("ui", "texto", ""), "grande", "seção ui do arquivo de ajustes")
	UiSettings.large_text = false
	Settings.reload()
	UiSettings.apply()
	assert_true(UiSettings.large_text, "relido do arquivo")
	_end()


func test_locales_from_i18n_files() -> void:
	_begin()
	var ls := UiSettings.available_locales()
	assert_true(ls.size() >= 1)
	assert_eq(ls[0], "pt_BR", "padrão primeiro")
	for l in ls:
		assert_true(FileAccess.file_exists("res://data/i18n/ui_%s.json" % l), l)
	assert_eq(UiSettings.locale_name("pt_BR"), "PORTUGUÊS")
	UiSettings.set_locale("xx_YY")
	assert_eq(UiSettings.locale(), "pt_BR", "idioma sem arquivo é ignorado")
	Settings.set_value("ui", "idioma", "xx_YY")
	assert_eq(UiSettings.locale(), "pt_BR", "salvo sem arquivo: volta ao padrão")
	_end()


func test_volume_without_or_with_audio_stays_in_range() -> void:
	_begin()
	for bus in UiSettings.BUSES:
		UiSettings.set_volume(bus, 0.3)
		assert_true(absf(UiSettings.volume(bus) - 0.3) < 0.011, "volume %s" % bus)
		UiSettings.set_volume(bus, 7.0)
		assert_eq(UiSettings.volume(bus), 1.0, "teto")
		UiSettings.set_volume(bus, -1.0)
		assert_eq(UiSettings.volume(bus), 0.0, "piso")
	UiSettings.play_ui(&"ui_mover")  # sem som/sem Audio: não quebra
	_end()


# --- OPÇÕES ---

func test_options_rows_and_layout() -> void:
	var o := OptionsMenu.new()
	assert_eq(o.rows(), [&"Master", &"Efeitos", &"Ambiente", &"Música", &"text", &"lang", &"back"] as Array[StringName])
	for size in SIZES:
		for safe in SAFES:
			var lay := OptionsMenu.layout(size, safe, 6)
			var usable := Rect2(safe.x, safe.y, size.x - safe.x - safe.z, size.y - safe.y - safe.w)
			assert_true(usable.encloses(lay[&"panel"]), "painel na área segura %s %s" % [size, safe])
			var prev := -1.0
			for r in lay[&"rows"]:
				var row: Rect2 = r[&"row"]
				assert_true((lay[&"panel"] as Rect2).encloses(row), "linha no painel")
				assert_true(row.position.y >= prev, "linhas em ordem")
				prev = row.end.y
				assert_true(row.encloses(r[&"minus"]) and row.encloses(r[&"plus"]))
				assert_true((r[&"minus"] as Rect2).size.x >= 24 and (r[&"minus"] as Rect2).size.y >= 20, "botão para o polegar")
				assert_false((r[&"minus"] as Rect2).intersects(r[&"plus"]))
			var back: Rect2 = lay[&"back"]
			assert_true(back.position.y >= prev, "VOLTAR embaixo")
			assert_true(back.end.y <= usable.end.y - 12, "cabe a dica")
			for k in OptionsMenu.ROW_LABELS:
				var label_w := PixelFont.measure(UiText.t(OptionsMenu.ROW_LABELS[k])) + 8
				var first: Dictionary = lay[&"rows"][0]
				assert_true((first[&"row"] as Rect2).position.x + label_w < (first[&"minus"] as Rect2).position.x, "rótulo cabe: %s" % k)


func test_options_touch_and_keys() -> void:
	_begin()
	var o := OptionsMenu.new()
	o.open()
	var size := Vector2(384, 216)
	var lay := OptionsMenu.layout(size, Vector4.ZERO, 6)
	UiSettings.set_volume(&"Efeitos", 0.5)
	var fx: Dictionary = lay[&"rows"][1]
	o.press_at((fx[&"plus"] as Rect2).get_center(), size)
	assert_true(absf(UiSettings.volume(&"Efeitos") - 0.6) < 0.011, "+ sobe 10%")
	o.press_at((fx[&"minus"] as Rect2).get_center(), size)
	o.press_at((fx[&"minus"] as Rect2).get_center(), size)
	assert_true(absf(UiSettings.volume(&"Efeitos") - 0.4) < 0.011, "- desce")
	assert_eq(o.selected, 1)
	var txt: Dictionary = lay[&"rows"][4]
	o.press_at((txt[&"row"] as Rect2).get_center(), size)
	assert_true(UiSettings.large_text, "tocar na linha troca o tamanho")
	o.key(_key(&"ui_left"))
	assert_false(UiSettings.large_text, "seta troca de volta")
	o.selected = 0
	o.key(_key(&"ui_down"))
	assert_eq(o.selected, 1)
	o.key(_key(&"ui_up"))
	o.key(_key(&"ui_up"))
	assert_eq(o.selected, 6, "dá a volta até VOLTAR")
	assert_false(o.closed)
	o.key(_key(&"ui_accept"))
	assert_true(o.closed, "Enter no VOLTAR fecha")
	o.open()
	o.key(_key(&"ui_cancel"))
	assert_true(o.closed, "Esc fecha")
	o.open()
	o.press_at((lay[&"back"] as Rect2).get_center(), size)
	assert_true(o.closed, "toque no VOLTAR fecha")
	_end()


func test_volume_clamps_at_ends() -> void:
	_begin()
	var o := OptionsMenu.new()
	UiSettings.set_volume(&"Música", 1.0)
	assert_false(o.adjust(&"Música", 1), "já no máximo")
	UiSettings.set_volume(&"Música", 0.0)
	assert_false(o.adjust(&"Música", -1), "já no zero")
	assert_true(o.adjust(&"Música", 1))
	assert_eq(o.value_text(&"Música"), "10%")
	_end()


# --- Tamanho do texto na leitura e no HUD ---

func test_large_text_in_reading_and_hud() -> void:
	_begin()
	var size := Vector2(384, 216)
	UiSettings.large_text = false
	var n_box: Rect2 = ReadingView.dialogue_layout(size).box
	var n_chars := ReadingView.chars_for(200)
	var n_lines := ReadingView.body_lines(Rect2(0, 0, 100, 100))
	UiSettings.large_text = true
	var g := ReadingView.dialogue_layout(size)
	assert_true((g.box as Rect2).size.y > n_box.size.y, "caixa cresce")
	assert_true((g.box as Rect2).end.y <= size.y, "caixa na tela")
	assert_true((g.box as Rect2).encloses(g.text), "texto na caixa")
	assert_eq(ReadingView.chars_for(200), n_chars / 2, "letras do dobro")
	assert_true(ReadingView.body_lines(Rect2(0, 0, 100, 100)) < n_lines)
	assert_eq(HudView.msg_scale("ACERTOU", size), 2, "mensagem grande")
	assert_eq(HudView.msg_scale("X".repeat(60), size), 1, "não cabe: normal")
	UiSettings.large_text = false
	assert_eq(HudView.msg_scale("ACERTOU", size), 1)
	_end()


# --- PAUSA ---

func test_pause_flow() -> void:
	var p := PauseMenu.new()
	var f := FakeUi.new()
	f.pause = p
	p.ui = f
	p.open()
	assert_true(p.is_open())
	assert_eq(PauseMenu.ITEMS, [&"resume", &"options", &"menu"] as Array[StringName])
	p.key(_key(&"ui_down"))
	assert_eq(p.selected, 1)
	p.key(_key(&"ui_accept"))
	assert_eq(p.mode, PauseMenu.Mode.OPTIONS, "abre OPÇÕES")
	p.key(_key(&"ui_cancel"))
	assert_eq(p.mode, PauseMenu.Mode.MAIN, "Esc volta à pausa")
	p.choose(&"menu")
	assert_eq(p.mode, PauseMenu.Mode.CONFIRM, "pede confirmação")
	assert_false(p.confirm_yes, "NÃO de partida")
	p.key(_key(&"ui_accept"))
	assert_eq(p.mode, PauseMenu.Mode.MAIN, "NÃO volta à pausa")
	assert_eq(f.to_menu, 0)
	p.choose(&"menu")
	p.key(_key(&"ui_right"))
	p.key(_key(&"ui_accept"))
	assert_eq(f.to_menu, 1, "SIM volta ao menu")
	p.open()
	p.key(_key(&"ui_cancel"))
	assert_eq(f.resumed, 1, "Esc na pausa continua")
	assert_false(p.is_open())
	p.ui = null  # quebra o ciclo de referências


func test_pause_touch_and_layout() -> void:
	for size in SIZES:
		for safe in SAFES:
			var usable := Rect2(safe.x, safe.y, size.x - safe.x - safe.z, size.y - safe.y - safe.w)
			var r := PauseMenu.button_rects(size, safe)
			for it in PauseMenu.ITEMS:
				assert_true(usable.encloses(r[it]), "botão na área segura")
				assert_true(PixelFont.measure(UiText.t(PauseMenu.LABELS[it])) <= (r[it] as Rect2).size.x - 8)
			assert_false((r[&"resume"] as Rect2).intersects(r[&"options"]))
			var c := PauseMenu.confirm_rects(size, safe)
			assert_true(usable.encloses(c[&"box"]))
			for o in [PauseMenu.YES, PauseMenu.NO]:
				assert_true((c[&"box"] as Rect2).encloses(c[o]))
				assert_true((c[o] as Rect2).size.y >= 32)
			for k in ["pause.menu_sub1", "pause.menu_sub2"]:
				assert_true(PixelFont.measure(UiText.t(k)) <= (c[&"box"] as Rect2).size.x - 8, k)
	var p := PauseMenu.new()
	var f := FakeUi.new()
	f.pause = p
	p.ui = f
	var size := Vector2(384, 216)
	p.open()
	var r := PauseMenu.button_rects(size)
	p.press_at((r[&"menu"] as Rect2).get_center(), size)
	assert_eq(p.mode, PauseMenu.Mode.CONFIRM)
	p.press_at((PauseMenu.confirm_rects(size)[PauseMenu.NO] as Rect2).get_center(), size)
	assert_eq(p.mode, PauseMenu.Mode.MAIN)
	p.press_at((r[&"resume"] as Rect2).get_center(), size)
	assert_eq(f.resumed, 1, "toque em CONTINUAR")
	p.ui = null


func test_pause_in_game_scene() -> void:
	var node: GameUi = load("res://src/ui/game_ui.tscn").instantiate()
	assert_not_null(node.get_node_or_null(^"Pause"), "PauseView na cena")
	assert_true(node.get_node(^"Pause").get_index() > node.get_node(^"Touch").get_index(), "recebe a entrada antes do toque")
	node.free()


# --- Título ---

func _menu() -> MainMenu:
	var m: MainMenu = load("res://src/ui/menu.gd").new()
	return m


func test_title_has_options_and_credits() -> void:
	var m := _menu()
	m.has_save = false
	assert_eq(m.options(), [&"test_room", &"campaign", &"options", &"credits"] as Array[StringName])
	assert_false(m.choose(&"options"), "não troca de cena")
	assert_eq(m.screen, MainMenu.Screen.OPTIONS)
	assert_eq(m.pending_scene, "")
	m.settings_menu.key(_key(&"ui_cancel"))
	assert_true(m.settings_menu.closed, "Esc fecha as OPÇÕES")
	m.screen = MainMenu.Screen.MAIN
	assert_false(m.choose(&"credits"))
	assert_eq(m.screen, MainMenu.Screen.CREDITS)
	assert_true(m.press_at(Vector2(10, 10)), "toque volta")
	assert_eq(m.screen, MainMenu.Screen.MAIN)
	m.free()


func test_title_rows_keyboard() -> void:
	var m := _menu()
	m.has_save = true
	m.size_override = Vector2(384, 216)
	m.selected = 1  # CAMPANHA
	m.move_row(1)
	assert_true(m.small_options().has(m.options()[m.selected]), "baixo vai para a fileira de baixo")
	m.move_row(1)
	assert_true(m.small_options().has(m.options()[m.selected]), "sem dar a volta")
	m.move_row(-1)
	assert_true(MainMenu.OPTIONS.has(m.options()[m.selected]), "cima volta aos grandes")
	m.free()


func test_title_small_row_layout() -> void:
	for size in SIZES:
		for safe in SAFES:
			for with_reset in [false, true]:
				var r := MainMenu.button_rects(size, safe, with_reset)
				var usable := Rect2(safe.x, safe.y, size.x - safe.x - safe.z, size.y - safe.y - safe.w)
				var small: Array = [MainMenu.SETTINGS, MainMenu.CREDITS]
				if with_reset:
					small.append(MainMenu.RESET)
				for i in small.size():
					var b: Rect2 = r[small[i]]
					assert_true(usable.encloses(b), "fileira de baixo na área segura")
					assert_false(b.intersects(r[&"test_room"]) or b.intersects(r[&"campaign"]))
					assert_true(PixelFont.measure(UiText.t(MainMenu.SMALL_LABELS[small[i]])) <= b.size.x - 8, "rótulo cabe")
					assert_true(b.size.y >= 24, "dá para tocar")
					if i > 0:
						assert_false(b.intersects(r[small[i - 1]]))
				var title_top := maxf(safe.y + 8.0, (r[&"test_room"] as Rect2).position.y - 58.0)
				assert_true(title_top + PixelFont.LINE_H * 4 + 1 + PixelFont.LINE_H <= (r[&"test_room"] as Rect2).position.y, "título e subtítulo acima")


func test_credits_fit() -> void:
	var ls := Credits.lines()
	assert_true(ls.size() >= 8, "lista de créditos")
	assert_true(ls[0].head, "começa com título")
	for l in ls:
		assert_true(PixelFont.measure(l.text) <= 320 - 48 - 8, "linha cabe: %s" % l.text)
	assert_true(Credits.height() + 40 <= 216 - 11, "cabe na altura")


func test_background_flash_is_brief() -> void:
	var on := 0
	for i in 1100:
		if TitleBackground.flash(i * 0.01) > 0.0:
			on += 1
	assert_true(on > 0 and on < 100, "relâmpago curto a cada %ds" % int(TitleBackground.FLASH_EVERY))
