extends "res://tests/test_case.gd"
## Folhas de sprite do protagonista e do infectado comum (T-012).


func _check_sheet(path: String) -> void:
	var sf := SpriteSheet.load_frames(path)
	assert_true(sf.has_animation(&"idle_down"), "%s: idle_down" % path)
	assert_true(sf.has_animation(&"walk_down"), "%s: walk_down" % path)
	assert_false(sf.has_animation(&"default"), "%s: sem animação vazia" % path)
	for anim in [&"idle_down", &"walk_down"]:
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
