extends "res://tests/test_case.gd"
## Valores de luz em data/luz.json (T-020).


func test_default_file_reads_all_sections() -> void:
	var cfg := LightConfig.load_file(LightConfig.DEFAULT_PATH)
	for section in ["ambiente", "lanterna", "penumbra", "sombras"]:
		assert_true(cfg.has(section), "seção " + section)
	assert_true(float(cfg["lanterna"]["alcance_px"]) > Perception.FLASHLIGHT_RANGE_PX, "lanterna mais longa")
	assert_true(LightConfig.ambient(cfg, true).v > 0.15, "ambiente de noite legível")


func test_merge_keeps_defaults_and_overrides() -> void:
	var cfg := LightConfig.merge({"lanterna": {"energia": 2, "desconhecida": 1}, "penumbra": {"raio_px": "x"}})
	assert_eq(float(cfg["lanterna"]["energia"]), 2.0, "número inteiro vale")
	assert_false(cfg["lanterna"].has("desconhecida"), "chave desconhecida ignorada")
	assert_eq(cfg["penumbra"]["raio_px"], LightConfig.DEFAULTS["penumbra"]["raio_px"], "tipo errado: padrão")
	assert_eq(cfg["ambiente"], LightConfig.DEFAULTS["ambiente"], "seção ausente: padrão")


func test_missing_file_gives_defaults() -> void:
	var cfg := LightConfig.load_file("res://data/nao_existe.json")
	assert_eq(cfg, LightConfig.merge({}))


func test_shadows_off_on_mobile_web() -> void:
	var cfg := LightConfig.merge({})
	assert_true(LightConfig.shadows(cfg, false), "PC: sombras")
	assert_false(LightConfig.shadows(cfg, true), "celular no navegador: sem sombras")
	assert_true(LightConfig.shadows(LightConfig.merge({"sombras": {"web_movel": true}}), true))
	assert_false(LightConfig.shadows(LightConfig.merge({"sombras": {"ativas": false}}), false))


func test_player_uses_config() -> void:
	var p := Player.new()
	p._ready()
	var lan: Dictionary = LightConfig.get_default()["lanterna"]
	assert_eq(p.flashlight_range, float(lan["alcance_px"]))
	assert_eq(p.flashlight.energy, float(lan["energia"]))
	p.aim_angle = 0.0
	assert_true(p.flashlight_lights(Vector2(p.flashlight_range - 5.0, 0)), "ilumina até o alcance novo")
	assert_false(p.flashlight_lights(Vector2(p.flashlight_range + 5.0, 0)))
	p.free()


func test_flashlight_hand_offsets_per_face() -> void:
	var cfg := LightConfig.load_file(LightConfig.DEFAULT_PATH)
	var down := LightConfig.hand_offset(cfg, &"down")
	var up := LightConfig.hand_offset(cfg, &"up")
	var right := LightConfig.hand_offset(cfg, &"right")
	var left := LightConfig.hand_offset(cfg, &"left")
	for o in [down, up, right, left]:
		assert_true(o.y < -8.0, "acima do pé (na mão)")
	assert_true(down.x > 0.0 and up.x < 0.0, "frente: mão à direita da tela; costas: à esquerda")
	assert_true(right.x > 0.0 and left.x < 0.0, "perfil: à frente do corpo")
	var custom := LightConfig.merge({"origem_lanterna": {"frente": [3, -7], "costas": "x"}})
	assert_eq(LightConfig.hand_offset(custom, &"down"), Vector2(3, -7), "ajuste pelo JSON")
	assert_eq(LightConfig.hand_offset(custom, &"up"), LightConfig.hand_offset(LightConfig.merge({}), &"up"), "inválido: padrão")


func test_player_flashlight_follows_hand() -> void:
	var p := Player.new()
	p._ready()
	var cfg := LightConfig.get_default()
	assert_eq(p.flashlight.position, LightConfig.hand_offset(cfg, &"down"), "começa de frente")
	for dir in [[Vector2.RIGHT, &"right"], [Vector2.UP, &"up"], [Vector2.LEFT, &"left"], [Vector2.DOWN, &"down"]]:
		p.update_facing(dir[0])
		assert_eq(p.face, dir[1])
		assert_eq(p.flashlight.position, LightConfig.hand_offset(cfg, dir[1]), "facho na mão: %s" % dir[1])
	p.free()
