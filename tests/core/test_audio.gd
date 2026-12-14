extends "res://tests/test_case.gd"
## T-110: ajustes (Settings) e autoload Audio sem depender dos .wav (stream de mentira).

const AudioScript := preload("res://src/core/audio.gd")
const TMP_CFG := "user://test_ajustes_t110.cfg"


func _with_tmp_settings() -> String:
	var old := Settings.path
	Settings.path = TMP_CFG
	if FileAccess.file_exists(TMP_CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_CFG))
	Settings.reload()
	return old


func _restore_settings(old: String) -> void:
	if FileAccess.file_exists(TMP_CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_CFG))
	Settings.path = old
	Settings.reload()


## Audio novo (fora da árvore: configura os players sem tocar) com sons em memória.
func _audio() -> Node:
	var a: Node = AudioScript.new()
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.data = PackedByteArray()
	wav.data.resize(2205 * 2)
	a.manifest = {
		"teste": {"arquivo": "res://mem/teste.wav", "barramento": "efeitos", "volume_db": -3, "loop": false},
		"amb_teste": {"arquivo": "res://mem/amb.wav", "barramento": "ambiente", "volume_db": 0, "loop": true},
		"clique": {"arquivo": "res://mem/teste.wav", "barramento": "ui", "volume_db": 0, "loop": false},
	}
	a._streams["res://mem/teste.wav"] = wav
	a._streams["res://mem/amb.wav#loop"] = wav
	return a


func test_settings_saves_on_set_and_reloads() -> void:
	var old := _with_tmp_settings()
	assert_eq(Settings.get_value("ui", "idioma", "pt_BR"), "pt_BR", "padrão sem arquivo")
	Settings.set_value("ui", "idioma", "en")
	Settings.set_value("audio", "musica", 0.25)
	assert_true(FileAccess.file_exists(TMP_CFG), "grava na hora")
	Settings.reload()
	assert_eq(Settings.get_value("ui", "idioma", ""), "en")
	assert_eq(Settings.get_value("audio", "musica", 1.0), 0.25)
	_restore_settings(old)


func test_buses_exist() -> void:
	AudioScript.ensure_buses()
	for b in [&"Master", &"Efeitos", &"Ambiente", &"Música", &"UI"]:
		assert_true(AudioServer.get_bus_index(b) >= 0, "barramento " + b)


func test_bus_key_accepts_accent_and_case() -> void:
	assert_eq(AudioScript.bus_key(&"Música"), "musica")
	assert_eq(AudioScript.bus_key("MUSICA"), "musica")
	assert_eq(AudioScript.bus_key(&"UI"), "ui")
	assert_eq(AudioScript.bus_key("Master"), "master")
	assert_eq(AudioScript.bus_key("nada"), "")


func test_volume_saved_and_applied() -> void:
	var old := _with_tmp_settings()
	var a := _audio()
	a.set_volume(&"Música", 0.5)
	assert_eq(a.volume(&"musica"), 0.5)
	assert_eq(Settings.get_value("audio", "musica", 0.0), 0.5, "salvo na seção audio")
	var idx := AudioServer.get_bus_index(&"Música")
	assert_true(absf(AudioServer.get_bus_volume_db(idx) - linear_to_db(0.5)) < 0.01)
	a.set_volume(&"Efeitos", 2.0)
	assert_eq(a.volume(&"Efeitos"), 1.0, "limita a 1")
	a.set_volume(&"Efeitos", 0.0)
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Efeitos")), "0 = mudo")
	a.set_volume(&"Efeitos", 1.0)
	a.set_volume(&"Música", a.DEFAULT_VOLUME["musica"])
	a.free()
	_restore_settings(old)


func test_missing_sound_is_silent() -> void:
	var a := _audio()
	assert_eq(a.play("nao_existe"), null)
	assert_eq(a.play("nao_existe", Vector2(10, 10)), null)
	assert_eq(a.play_ui("nao_existe"), null)
	a.set_ambient("nao_existe")
	a.set_music("nao_existe")
	assert_false(a.has_sound("nao_existe"))
	assert_true(a.history.has("nao_existe"), "pedido fica no histórico")
	a.free()


func test_play_uses_manifest_bus_and_position() -> void:
	var a := _audio()
	var p: Node = a.play("teste")
	assert_true(p is AudioStreamPlayer, "não posicional")
	if p:
		assert_eq(p.bus, &"Efeitos")
		assert_eq(p.volume_db, -3.0)
	var p2: Node = a.play("teste", Vector2(40, 8))
	assert_true(p2 is AudioStreamPlayer2D, "posicional")
	if p2:
		assert_eq((p2 as Node2D).position, Vector2(40, 8))
	var u: Node = a.play_ui("clique")
	assert_true(u != null and u.bus == &"UI")
	a.free()


func test_ambient_loops_and_switches_off() -> void:
	var a := _audio()
	a.set_ambient("amb_teste")
	assert_eq(a.ambient_id, "amb_teste")
	assert_eq(a._playing_ambient, "amb_teste")
	assert_eq(a._ambient.bus, &"Ambiente")
	assert_true(a._ambient.stream is AudioStreamWAV)
	a.set_ambient("")
	assert_eq(a._playing_ambient, "")
	a.free()


func test_web_waits_first_gesture() -> void:
	var a := _audio()
	a.unlocked = false
	assert_eq(a.play("teste"), null, "efeito antes do gesto é descartado")
	a.set_ambient("amb_teste")
	assert_eq(a._playing_ambient, "", "ambiente espera")
	var ev := InputEventScreenTouch.new()
	ev.pressed = true
	a._input(ev)
	assert_true(a.unlocked)
	assert_eq(a._playing_ambient, "amb_teste", "ambiente começa no desbloqueio")
	a.free()


func test_variations_by_id_or_path() -> void:
	var a := _audio()
	assert_eq(a._variation_path("passo_terra_2"), "res://assets/audio/passo_terra_2.wav")
	assert_eq(a._variation_path("res://x/y.wav"), "res://x/y.wav")
	assert_eq(a._variation_path({"arquivo": "res://z.wav"}), "res://z.wav")
	a.free()
