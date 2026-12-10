extends "res://tests/test_case.gd"
## Sprites animados do protagonista e do infectado comum (T-012; folhas iso da T-050).


func test_actors_use_animated_sprites() -> void:
	var p := Player.new()
	p._ready()
	assert_not_null(p.sprite)
	assert_eq(p.sprite.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST)
	assert_eq(p.sprite.offset, -SpriteSheet.foot_of(SpriteSheet.PROTAGONIST), "pé no ponto de colisão")
	p.update_animation(Player.WALK_SPEED)
	assert_eq(p.sprite.animation, &"walk_s")
	assert_eq(p.sprite.speed_scale, 1.0)
	p.update_animation(Player.RUN_SPEED)
	assert_true(p.sprite.speed_scale > 1.4, "correndo anima mais rápido")
	p.update_animation(0.0)
	assert_eq(p.sprite.animation, &"idle_s")
	p.free()
	var r := Infected.new()
	r.kind = &"runner"
	r._ready()
	assert_not_null(r.sprite)
	assert_eq(r.sprite.self_modulate, Infected.RUNNER_MODULATE, "corredor com outra modulação")
	r.update_animation(Infected.WALK_ANIM_SPEED * 2.0)
	assert_eq(r.sprite.animation, &"walk_s")
	assert_eq(r.sprite.speed_scale, 2.0)
	r.free()


func test_actors_look_by_movement_and_aim() -> void:
	var p := Player.new()
	p._ready()
	p.update_facing(Vector2(0, -72))
	assert_eq(p.look, Vector2(0, -72), "anda: olha para onde anda")
	p.update_facing(Vector2.ZERO)
	assert_eq(p.look, Vector2(0, -72), "parado mantém")
	p.aimed = true
	p.aim_angle = PI  # mira à esquerda manda
	p.update_facing(Vector2(0, 72))
	assert_true(p.look.distance_to(Vector2.LEFT) < 0.001)
	p.free()
	var e := Infected.new()
	e._ready()
	e.update_facing(Vector2(-30, 0))
	assert_eq(e.look, Vector2(-30, 0))
	e.state = Infected.State.CHASE
	e.update_facing(Vector2(-30, 0), Vector2(0, 100))
	assert_eq(e.look, Vector2(0, 100), "perseguindo olha para o protagonista")
	e.state = Infected.State.WANDER
	e.in_turn = true
	e.update_facing(Vector2.ZERO, Vector2(0, -100))
	assert_eq(e.look, Vector2(0, -100), "em turno olha para o protagonista")
	e.free()
