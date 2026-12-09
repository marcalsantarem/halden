extends "res://tests/test_case.gd"
## T-031: preset web como PWA instalável (tela cheia, paisagem, ícones, metas do iOS).


func _preset() -> ConfigFile:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK, "export_presets.cfg não carregou")
	return cfg


func test_pwa_enabled_fullscreen_landscape() -> void:
	var cfg := _preset()
	var o := "preset.0.options"
	assert_eq(cfg.get_value("preset.0", "name"), "Web")
	assert_true(cfg.get_value(o, "progressive_web_app/enabled", false), "PWA desligado")
	assert_eq(cfg.get_value(o, "progressive_web_app/display"), 0)  # 0 = fullscreen
	assert_eq(cfg.get_value(o, "progressive_web_app/orientation"), 1)  # 1 = landscape
	var bg: Color = cfg.get_value(o, "progressive_web_app/background_color", Color.WHITE)
	assert_true(bg.get_luminance() < 0.1, "fundo do PWA deve ser escuro")


func test_pwa_icons_exist_with_right_size() -> void:
	var cfg := _preset()
	for size in [144, 180, 512]:
		var path: String = cfg.get_value("preset.0.options", "progressive_web_app/icon_%dx%d" % [size, size], "")
		assert_true(FileAccess.file_exists(path), "ícone ausente: %s" % path)
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		assert_not_null(img, "ícone ilegível: %s" % path)
		if img:
			assert_eq(img.get_size(), Vector2i(size, size))
	assert_eq(ProjectSettings.get_setting("application/config/icon"), "res://assets/icones/icone_512.png")


func test_head_include_has_ios_meta_tags() -> void:
	var head: String = _preset().get_value("preset.0.options", "html/head_include", "")
	for tag in ["apple-mobile-web-app-capable", "apple-mobile-web-app-status-bar-style", "theme-color"]:
		assert_true(head.contains(tag), "falta meta %s" % tag)
