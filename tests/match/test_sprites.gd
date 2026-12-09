extends "res://tests/test_case.gd"
## Folhas de sprite do protagonista e do infectado comum (T-012).


func _check_sheet(path: String) -> void:
	var sf := SpriteSheet.load_frames(path)
	assert_true(sf.has_animation(&"idle_down"), "%s: idle_down" % path)
	assert_true(sf.has_animation(&"walk_down"), "%s: walk_down" % path)
	assert_eq(sf.get_animation_names().size(), 6, "%s: 6 tags" % path)
	assert_false(sf.has_animation(&"default"), "%s: sem animação vazia" % path)
	for anim in [&"idle_down", &"walk_down", &"idle_up", &"walk_up", &"idle_side", &"walk_side"]:
		assert_eq(sf.get_frame_count(anim), 4, "%s: 4 quadros em %s" % [path, anim])
		assert_true(sf.get_animation_loop(anim))
		var tex := sf.get_frame_texture(anim, 0)
		assert_not_null(tex, "%s: textura" % path)
		if tex:
			assert_eq(tex.get_size(), Vector2(32, 48), "%s: quadro 32×48" % path)


func test_protagonist_sheet_tags() -> void:
	_check_sheet(SpriteSheet.PROTAGONIST)
	var sf := SpriteSheet.load_frames(SpriteSheet.PROTAGONIST)
	assert_eq(sf.get_frame_duration(&"idle_down", 0), 260.0, "ms do JSON")
	assert_eq(sf.get_frame_duration(&"walk_down", 0), 140.0)


func test_infected_sheet_tags_and_eyes() -> void:
	_check_sheet(SpriteSheet.INFECTED)
	var sf := SpriteSheet.load_frames(SpriteSheet.INFECTED)
	assert_eq(sf.get_frame_duration(&"walk_down", 0), 220.0, "ms próprio do quadro")
	assert_eq(sf.get_frame_duration(&"walk_down", 2), 300.0)
	var eyes := SpriteSheet.pixels_with(SpriteSheet.INFECTED, &"idle_down", Infected.EYE_COLORS)
	assert_eq(eyes.size(), 4)
	assert_true(not eyes.is_empty() and eyes[0].size() >= 2, "olhos achados no quadro")


func test_actors_use_animated_sprites() -> void:
	var p := Player.new()
	p._ready()
	assert_not_null(p.sprite)
	assert_eq(p.sprite.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST)
	assert_eq(p.sprite.offset, -SpriteSheet.FOOT, "pé no ponto de colisão")
	p.update_animation(Player.WALK_SPEED)
	assert_eq(p.sprite.animation, &"walk_down")
	assert_eq(p.sprite.speed_scale, 1.0)
	p.update_animation(Player.RUN_SPEED)
	assert_true(p.sprite.speed_scale > 1.4, "correndo anima mais rápido")
	p.update_animation(0.0)
	assert_eq(p.sprite.animation, &"idle_down")
	p.free()
	var r := Infected.new()
	r.kind = &"runner"
	r._ready()
	assert_not_null(r.sprite)
	assert_eq(r.sprite.self_modulate, Infected.RUNNER_MODULATE, "corredor com outra modulação")
	r.update_animation(Infected.WALK_ANIM_SPEED * 2.0)
	assert_eq(r.sprite.animation, &"walk_down")
	assert_eq(r.sprite.speed_scale, 2.0)
	r.free()


func test_six_tags_keep_frame_times() -> void:
	var sf := SpriteSheet.load_frames(SpriteSheet.PROTAGONIST)
	for anim in [&"idle_up", &"walk_up", &"idle_side", &"walk_side"]:
		assert_true(sf.get_frame_duration(anim, 0) > 1.0, "ms do JSON em %s" % anim)
	var a: AtlasTexture = sf.get_frame_texture(&"walk_side", 3)
	assert_eq(a.region.position, Vector2(23 * 32, 0), "walk_side termina no quadro 23")


func test_face_dir_axes() -> void:
	assert_eq(SpriteSheet.face_dir(Vector2.DOWN), &"down")
	assert_eq(SpriteSheet.face_dir(Vector2.UP), &"up")
	assert_eq(SpriteSheet.face_dir(Vector2.RIGHT), &"right")
	assert_eq(SpriteSheet.face_dir(Vector2.LEFT), &"left")
	assert_eq(SpriteSheet.face_dir(Vector2(3, 1)), &"right", "|x| > |y|: lado")
	assert_eq(SpriteSheet.face_dir(Vector2(-1, -3), &"left"), &"up")
	assert_eq(SpriteSheet.face_dir(Vector2.ZERO, &"left"), &"left", "parado mantém")


func test_face_dir_hysteresis() -> void:
	var diag := Vector2(1.1, 1.0)  # quase 45°, x um pouco maior
	assert_eq(SpriteSheet.face_dir(diag, &"down"), &"down", "não troca na diagonal")
	assert_eq(SpriteSheet.face_dir(diag, &"right"), &"right")
	assert_eq(SpriteSheet.face_dir(Vector2(1.0, 1.1), &"right"), &"right", "mantém lado")
	assert_eq(SpriteSheet.face_dir(Vector2(2.0, 1.0), &"down"), &"right", "x vence com folga")
	assert_eq(SpriteSheet.face_dir(Vector2(1.0, 2.0), &"right"), &"down", "y vence com folga")
	assert_eq(SpriteSheet.face_dir(Vector2(-1.0, 1.1), &"right"), &"left", "lado oposto troca o flip")


func test_anim_for_and_flip() -> void:
	assert_eq(SpriteSheet.anim_for(true, &"left"), &"walk_side")
	assert_eq(SpriteSheet.anim_for(false, &"right"), &"idle_side")
	assert_eq(SpriteSheet.anim_for(true, &"up"), &"walk_up")
	assert_eq(SpriteSheet.anim_for(false, &"down"), &"idle_down")
	var s := SpriteSheet.make_sprite(SpriteSheet.INFECTED)
	SpriteSheet.apply(s, true, &"left")
	assert_eq(s.animation, &"walk_side")
	assert_true(s.flip_h, "esquerda espelha o perfil direito")
	SpriteSheet.apply(s, false, &"right")
	assert_false(s.flip_h)
	s.free()


func test_actors_face_movement_and_aim() -> void:
	var p := Player.new()
	p._ready()
	p.update_facing(Vector2(0, -72))
	p.update_animation(Player.WALK_SPEED)
	assert_eq(p.sprite.animation, &"walk_up", "anda para cima: de costas")
	p.update_facing(Vector2.ZERO)
	p.update_animation(0.0)
	assert_eq(p.sprite.animation, &"idle_up", "parado mantém a direção")
	p.aimed = true
	p.aim_angle = PI  # mira à esquerda manda
	p.update_facing(Vector2(0, 72))
	p.update_animation(Player.WALK_SPEED)
	assert_eq(p.sprite.animation, &"walk_side")
	assert_true(p.sprite.flip_h)
	p.free()
	var e := Infected.new()
	e._ready()
	e.update_facing(Vector2(-30, 0))
	assert_eq(e.face, &"left")
	e.state = Infected.State.CHASE
	e.update_facing(Vector2(-30, 0), Vector2(0, 100))
	assert_eq(e.face, &"down", "perseguindo olha para o protagonista")
	e.state = Infected.State.WANDER
	e.in_turn = true
	e.update_facing(Vector2.ZERO, Vector2(0, -100))
	assert_eq(e.face, &"up", "em turno olha para o protagonista")
	e.free()
