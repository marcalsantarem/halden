extends "res://tests/test_case.gd"
## Personagens na sala iso (T-048): 8 direções pela tela com histerese e espelho, controle
## relativo à tela, lanterna saindo da mão por direção, mira do peito, anéis projetados,
## vagas e enquadramento no turno.


class Room extends "res://src/match/test_room.gd":
	var infected: Array = []
	var wall_at := INF  # x da parede dublê (move_actor para antes dela); INF = sem parede

	func infected_list() -> Array:
		return infected.filter(func(e): return is_instance_valid(e) and e.hp > 0)

	func has_los(_a: Vector2, _b: Vector2) -> bool:
		return true

	func is_lit(_p: Vector2) -> bool:
		return true

	func player_lit() -> bool:
		return true

	func emit_noise(_o: Vector2, _r: float, _s: Node) -> void:
		pass

	func move_actor(a: Node2D, to: Vector2) -> Vector2:
		if to.x <= wall_at:
			return to
		var from := a.global_position if a.is_inside_tree() else a.position
		return Vector2(wall_at - 1.0, from.y + (to.y - from.y) * (wall_at - 1.0 - from.x) / (to.x - from.x))


var data := CombatData.load_default()
var nodes: Array = []

## Teclas (vetor da tela) → direção iso esperada.
const KEYS := [[Vector2(1, 0), 0], [Vector2(1, 1), 1], [Vector2(0, 1), 2], [Vector2(-1, 1), 3],
	[Vector2(-1, 0), 4], [Vector2(-1, -1), 5], [Vector2(0, -1), 6], [Vector2(1, -1), 7]]


func _player() -> Player:
	var p := Player.new()
	p._ready()
	p.setup(data)
	nodes.append(p)
	return p


func _enemy(pos: Vector2) -> Infected:
	var e := Infected.new()
	e.position = pos
	e._ready()
	e.setup(data["enemies"]["common"])
	nodes.append(e)
	return e


func _teardown() -> void:
	for n in nodes:
		if is_instance_valid(n):
			n.free()
	nodes.clear()


func test_keys_give_8_directions_on_screen() -> void:
	for k in KEYS:
		var v: Vector2 = k[0].normalized()
		var w := IsoMath.input_to_world(v)
		assert_true(absf(w.length() - 1.0) < 0.001, "intensidade mantida %s" % v)
		assert_eq(IsoMath.dir8_ground(IsoMath.to_screen(w), 2), k[1], "tecla %s" % k[0])
		assert_true(IsoMath.dir8_world(k[1]).distance_to(w.normalized()) < 0.001, "no centro do setor %s" % k[0])
	# Cima sobe na tela; diagonal de duas teclas segue o eixo do piso (2:1 na tela).
	assert_true(IsoMath.to_screen(IsoMath.input_to_world(Vector2(0, -1))).normalized().distance_to(Vector2(0, -1)) < 0.001)
	assert_true(IsoMath.input_to_world(Vector2(1, -1).normalized()).distance_to(Vector2(0, -1)) < 0.001, "W+D = -Y do mundo")
	# Joystick fora da diagonal exata segue a tela.
	var j := Vector2(0.9, -0.3)
	assert_true(IsoMath.to_screen(IsoMath.input_to_world(j)).normalized().distance_to(j.normalized()) < 0.001)


func test_dir8_hysteresis() -> void:
	var border := deg_to_rad(22.5)  # borda entre se (0°) e s (45°) no chão
	var just_past := IsoMath.to_screen(Vector2.from_angle(border + deg_to_rad(4.0)))
	assert_eq(IsoMath.dir8_ground(just_past, 1), 1, "passou pouco da borda: mantém se")
	assert_eq(IsoMath.dir8_ground(just_past, 2), 2, "já em s: fica")
	var far_past := IsoMath.to_screen(Vector2.from_angle(border + deg_to_rad(15.0)))
	assert_eq(IsoMath.dir8_ground(far_past, 1), 2, "passou bem da borda: troca")
	assert_eq(IsoMath.dir8_ground(Vector2.ZERO, 6), 6, "parado mantém")


func test_iso_sheet_tags_and_mirror() -> void:
	for path in [SpriteSheet.PROTAGONIST, SpriteSheet.INFECTED]:
		var sf := SpriteSheet.load_frames(path)
		for d in 8:
			for walking in [false, true]:
				assert_true(sf.has_animation(SpriteSheet.anim_for(walking, d)), "%s %d" % [path, d])
	var s := SpriteSheet.make_sprite(SpriteSheet.PROTAGONIST)
	var want := {0: ["walk_e", false], 1: ["walk_se", false], 2: ["walk_s", false], 3: ["walk_se", true],
		4: ["walk_e", true], 5: ["walk_ne", true], 6: ["walk_n", false], 7: ["walk_ne", false]}
	for d in want:
		SpriteSheet.apply(s, true, d)
		assert_eq(String(s.animation), want[d][0], "dir %d" % d)
		assert_eq(s.flip_h, want[d][1], "espelho dir %d" % d)
	s.free()


func test_attach_uses_iso_sheet_and_8_directions() -> void:
	var p := _player()
	var e := _enemy(Vector2(200, 100))
	var pv := IsoActorView.attach(p)
	var ev := IsoActorView.attach(e)
	assert_eq(p.sheet, SpriteSheet.PROTAGONIST)
	assert_eq(e.sheet, SpriteSheet.INFECTED)
	assert_true(p.dir8 >= 0 and e.dir8 >= 0, "8 direções ligadas")
	assert_eq(p.sprite.sprite_frames, SpriteSheet.load_frames(SpriteSheet.PROTAGONIST))
	assert_eq(p.sprite.get_parent(), pv, "sprite desenhado na tela")
	# Olhar para oeste na tela (mundo -X-Y... = w): perfil espelhado, andando.
	p.look = IsoMath.input_to_world(Vector2(-1, 0))
	pv._process(0.016)
	assert_eq(pv.dir8, 4)
	assert_eq(p.dir8, 4)
	p.update_animation(Player.WALK_SPEED)
	assert_eq(String(p.sprite.animation), "walk_e")
	assert_true(p.sprite.flip_h, "w = e espelhado")
	# Infectado perseguindo olha para o jogador (à esquerda na tela).
	p.position = Vector2(100, 100)
	e.state = Infected.State.CHASE
	e.update_facing(Vector2.ZERO, p.position)
	ev._process(0.016)
	assert_eq(ev.dir8, IsoMath.dir8_ground(IsoMath.to_screen(p.position - e.position), 2))
	e.update_animation(0.0)
	assert_true(String(e.sprite.animation).begins_with("idle_"))
	_teardown()


func test_moan_silhouette_uses_iso_sheet() -> void:
	var e := _enemy(Vector2(50, 50))
	IsoActorView.attach(e)
	var eyes: Array = SpriteSheet.pixels_with(e.sheet, e.sprite.animation, Infected.EYE_COLORS)
	assert_eq(eyes.size(), e.sprite.sprite_frames.get_frame_count(e.sprite.animation), "olhos por quadro da folha iso")
	_teardown()


func test_flashlight_from_hand_per_iso_direction() -> void:
	var cfg := LightConfig.get_default()
	assert_true(cfg.has("origem_lanterna_iso"), "seção nova em data/luz.json")
	for d in 8:
		assert_true(LightConfig.hand_offset(cfg, d) != Vector2.ZERO, "dir %d" % d)
	# Espelho: sw/w/nw = se/e/ne com x trocado (a lanterna troca de mão).
	for pair in [[1, 3], [0, 4], [7, 5]]:
		var a := LightConfig.hand_offset(cfg, pair[0])
		var b := LightConfig.hand_offset(cfg, pair[1])
		assert_eq(b, Vector2(-a.x, a.y), "espelho %s" % [pair])
	var custom := LightConfig.merge({"origem_lanterna_iso": {"n": [1, -40], "s": "x"}})
	assert_eq(LightConfig.hand_offset(custom, 6), Vector2(1, -40))
	assert_eq(LightConfig.hand_offset(custom, 2), Vector2(-7, -19), "inválido: padrão")
	# Na vista: o facho fica no ponto do mundo que a projeção leva à lente desenhada.
	var p := _player()
	var v := IsoActorView.attach(p)
	for d in 8:
		v.apply_direction(d)
		v.place_flashlight()
		assert_true(IsoMath.to_screen(p.flashlight.position).distance_to(LightConfig.hand_offset(cfg, d)) < 0.01, "dir %d" % d)
	_teardown()


func test_flashlight_stops_at_wall_behind() -> void:
	var room := Room.new()
	var p := _player()
	p.position = Vector2(100, 100)
	p.room = room
	room.wall_at = 105.0  # parede logo a leste do pé
	var v := IsoActorView.attach(p)
	v.apply_direction(0)  # e: lente à direita na tela = +X-Y no mundo
	v.place_flashlight()
	assert_true(p.position.x + p.flashlight.position.x < 105.0, "facho não nasce atrás da parede")
	room.free()
	_teardown()


func test_mouse_aims_from_chest_on_screen() -> void:
	var room := Room.new()
	var p := _player()
	p.position = Vector2(200, 200)
	var target := Vector2(260, 180)
	# Mouse no peito do alvo (20 px acima do pé, na tela): mira no alvo.
	var mouse := IsoMath.to_world(IsoMath.to_screen(target) + IsoActorView.CHEST)
	var aim := room.mouse_aim_point(mouse)
	assert_true(absf(angle_difference((aim - p.position).angle(), (target - p.position).angle())) < 0.001)
	room.free()
	_teardown()


func test_rings_project_to_ellipses() -> void:
	var room := Room.new()
	var c := Vector2(300, 200)
	var pts := room.ring_points(c, CombatRules.NEAR_PX, 64)
	var box := Rect2(IsoMath.to_screen(pts[0]), Vector2.ZERO)
	for w in pts:
		assert_true(absf(w.distance_to(c) - CombatRules.NEAR_PX) < 0.01, "raio no mundo")
		box = box.expand(IsoMath.to_screen(w))
	assert_true(absf(box.size.x / box.size.y - 2.0) < 0.05, "elipse 2:1 na tela (%s)" % box.size)
	room.free()


func test_iso_turn_spots_and_framing() -> void:
	var room := Room.new()
	var p := _player()
	p.room = room
	room.player = p
	room.hud = null
	var tc := TurnController.new()
	tc.animate = false
	tc.rng.seed = 3
	tc.setup(room, p, data)
	room.turn = tc
	nodes.append(tc)
	room.iso_cam = IsoCamera.new()
	nodes.append(room.iso_cam)
	var list := [_enemy(Vector2(70, 0)), _enemy(Vector2(74, 2)), _enemy(Vector2(78, -2))]
	room.infected = list
	IsoActorView.attach(p)
	for e in list:
		e.room = room
		IsoActorView.attach(e)
	tc.start(&"contact", list)
	for i in 2:
		tc.do_action(&"aim" if not p.aimed else &"flashlight")
	var gap := float(data["encounter"]["spacing_px"])
	for i in list.size():
		assert_true(list[i].position.length() >= CombatRules.CONTACT_PX - 1.0, "vaga fora do jogador")
		for j in range(i + 1, list.size()):
			assert_true(list[i].position.distance_to(list[j].position) >= gap - 0.01, "vagas espaçadas")
	# Enquadramento na tela: grupo à direita-baixo na tela puxa a câmera para lá.
	for e in list:
		e.position = Vector2(150, -20)
	list[1].position = Vector2(160, 10)
	var off := room.frame_encounter()
	assert_true(off.x > 0.0, "câmera vai para o grupo (%s)" % off)
	assert_eq(room.iso_cam.offset, off, "fora da árvore: offset direto")
	room.free()
	_teardown()


class FakeRoom extends Node:
	var player: Node2D


## QA H1: infectado colado no jogador (agarrão, Perto) é desenhado de lado na tela.
func test_contact_nudge_keeps_player_visible() -> void:
	assert_eq(IsoActorView.contact_nudge(Vector2(0, 17), 24.0, 2), IsoActorView.NUDGE_MIN_DX, "bem na frente: de lado")
	assert_eq(IsoActorView.contact_nudge(Vector2(0, 17), 24.0, 3), -IsoActorView.NUDGE_MIN_DX, "lado pelo id")
	assert_eq(IsoActorView.contact_nudge(Vector2(-6, 10), 20.0), -(IsoActorView.NUDGE_MIN_DX - 6.0), "completa para o lado dele")
	assert_eq(IsoActorView.contact_nudge(Vector2(30, 15), 24.0), 0.0, "já de lado: nada")
	assert_eq(IsoActorView.contact_nudge(Vector2(0, 30), IsoActorView.NUDGE_RANGE_PX), 0.0, "longe: nada")
	var p := _player()
	var e := _enemy(Vector2(116, 116))  # ~23 px na frente (embaixo na tela)
	p.position = Vector2(100, 100)
	var r := FakeRoom.new()
	r.player = p
	nodes.append(r)
	e.room = r
	var ev := IsoActorView.attach(e)
	ev._process(1.0)
	var off := IsoMath.to_screen(ev.position)
	assert_true(absf(absf(off.x) - IsoActorView.NUDGE_MIN_DX) < 0.01 and absf(off.y) < 0.01, "desenho de lado %s" % off)
	assert_eq(e.position, Vector2(116, 116), "o corpo não sai do lugar")
	e.position = Vector2(200, 200)
	ev._process(1.0)
	assert_true(ev.position.length() < 0.01, "longe: volta")
	_teardown()


## QA H1: com o jogador caído, quem está na frente sai de lado na tela; atrás, para longe.
func test_stand_off_from_fallen_player() -> void:
	var front := Infected.stand_off_dir(Vector2(17, 17))
	assert_true(absf(front.x + front.y) < 0.001 and front.length() > 0.99, "na frente: de lado %s" % front)
	var behind := Infected.stand_off_dir(Vector2(-17, -10))
	assert_true(behind.distance_to(Vector2(-17, -10).normalized()) < 0.001, "atrás: para longe")
	var mixed := Infected.stand_off_dir(Vector2(24, 2))
	assert_true(mixed.x + mixed.y <= 0.001 and mixed.x > 0.0, "não vai para a frente do corpo")


## QA H10: no toque, sem o joystick direito (mesma direção repetida), a lanterna segue a caminhada.
func test_touch_flashlight_follows_walk() -> void:
	var p := _player()
	var right := Vector2(1, 0)
	p.aim_external_dir(right)
	var walk := IsoMath.input_to_world(Vector2(0, 1))
	p.follow_walk(walk, 0.1)
	p.aim_external_dir(right)
	assert_true(absf(angle_difference(p.aim_angle, p.input_to_world(right).angle())) < 0.001, "joystick acabou de mexer: mira manda")
	p.follow_walk(walk, Player.WALK_AIM_AFTER_S)
	p.aim_external_dir(right)
	assert_true(absf(angle_difference(p.aim_angle, walk.angle())) < 0.001, "solto: segue a caminhada")
	assert_true(absf(angle_difference(p.flashlight.rotation, walk.angle())) < 0.001, "facho junto")
	p.follow_walk(Vector2.ZERO, 1.0)
	assert_true(absf(angle_difference(p.aim_angle, walk.angle())) < 0.001, "parado: fica")
	var left := Vector2(-1, 0)
	p.aim_external_dir(left)
	p.follow_walk(walk, 0.1)
	assert_true(absf(angle_difference(p.aim_angle, p.input_to_world(left).angle())) < 0.001, "joystick de novo: mira manda")
	_teardown()
