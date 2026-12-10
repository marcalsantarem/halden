extends "res://tests/test_case.gd"
## Projeção iso (T-045): ida e volta mundo ↔ tela, transformação, profundidade, 8 sentidos,
## entrada e câmera.


func _near(a: Vector2, b: Vector2, eps := 0.001) -> bool:
	return a.distance_to(b) <= eps


func test_round_trip() -> void:
	for w in [Vector2.ZERO, Vector2(80, 170), Vector2(960, 480), Vector2(-33.5, 12.25), Vector2(470, 0)]:
		assert_true(_near(IsoMath.to_world(IsoMath.to_screen(w)), w), "mundo→tela→mundo %s" % w)
	for s in [Vector2(10, -4), Vector2(-480, 240), Vector2(0.5, 0.25)]:
		assert_true(_near(IsoMath.to_screen(IsoMath.to_world(s)), s), "tela→mundo→tela %s" % s)


func test_projection_is_2_to_1() -> void:
	assert_eq(IsoMath.to_screen(Vector2(16, 0)), Vector2(16, 8), "+X do mundo: direita-baixo")
	assert_eq(IsoMath.to_screen(Vector2(0, 16)), Vector2(-16, 8), "+Y do mundo: esquerda-baixo")
	# Ladrilho 16×16 do mundo vira losango 32×16 na tela.
	var b := IsoMath.screen_bounds(Rect2(0, 0, 16, 16))
	assert_eq(b.size, Vector2(32, 16))


func test_transform_matches_functions() -> void:
	var t := IsoMath.transform()
	var inv := IsoMath.inverse_basis()
	for w in [Vector2(3, 7), Vector2(-20, 44), Vector2(500, 250)]:
		assert_true(_near(t * w, IsoMath.to_screen(w)), "transform = to_screen")
		assert_true(_near(inv * (t * w), w), "inverse_basis desfaz a base")
	assert_true(_near((t * inv) * Vector2(5, -9), Vector2(5, -9)), "sprite na vista fica sem distorção")


func test_world_distances_unchanged() -> void:
	# A lógica não muda: 180 px do gatilho continuam 180 px no mundo, em qualquer direção.
	var a := Vector2(100, 100)
	for dir in [Vector2.RIGHT, Vector2.DOWN, Vector2(1, 1).normalized()]:
		var b: Vector2 = a + dir * 180.0
		var back := IsoMath.to_world(IsoMath.to_screen(b)) - IsoMath.to_world(IsoMath.to_screen(a))
		assert_true(absf(back.length() - 180.0) < 0.001)


func test_depth_order() -> void:
	# Mais perto da câmera (x + y maior) desenha por cima.
	assert_true(IsoMath.z_for(Vector2(100, 100)) < IsoMath.z_for(Vector2(101, 100)))
	assert_true(IsoMath.z_for(Vector2(100, 100)) < IsoMath.z_for(Vector2(100, 101)))
	assert_eq(IsoMath.z_for(Vector2(150, 50)), IsoMath.z_for(Vector2(50, 150)), "mesma linha da tela")
	assert_true(IsoMath.z_for(Vector2(960, 480)) <= IsoMath.Z_MAX)
	assert_true(IsoMath.FLOOR_Z < IsoMath.z_for(Vector2.ZERO), "chão abaixo de tudo")


func test_dir8() -> void:
	assert_eq(IsoMath.dir8(Vector2(1, 0)), 0)
	assert_eq(IsoMath.dir8(Vector2(1, 1)), 1)
	assert_eq(IsoMath.dir8(Vector2(0, 1)), 2)
	assert_eq(IsoMath.dir8(Vector2(-1, 0)), 4)
	assert_eq(IsoMath.dir8(Vector2(0, -1)), 6)
	assert_eq(IsoMath.dir8(Vector2(1, -1)), 7)
	assert_eq(IsoMath.dir8(Vector2.ZERO, 5), 5, "vetor nulo mantém")
	# Andar em +X do mundo aparece como baixo-direita... na tela (2:1 dá ~27°, arredonda p/ 1).
	assert_eq(IsoMath.dir8(IsoMath.to_screen(Vector2.RIGHT)), 1)


func test_input_to_world_screen_relative() -> void:
	# Padrão: "cima" sobe na tela, mantendo a intensidade (joystick analógico).
	var up := IsoMath.input_to_world(Vector2(0, -1))
	assert_true(absf(up.length() - 1.0) < 0.001)
	assert_true(_near(IsoMath.to_screen(up).normalized(), Vector2(0, -1)))
	var half := IsoMath.input_to_world(Vector2(0.5, 0))
	assert_true(absf(half.length() - 0.5) < 0.001)
	assert_true(_near(IsoMath.to_screen(half).normalized(), Vector2(1, 0)))
	assert_eq(IsoMath.input_to_world(Vector2.ZERO), Vector2.ZERO)


func test_camera_centers_target() -> void:
	var view := Vector2(468, 216)
	var w := Vector2(80, 170)
	var xf := IsoCamera.canvas_xform(IsoMath.to_screen(w), 0.8, view)
	assert_true(_near(xf * w, view * 0.5, 0.6), "alvo no meio da tela")
	assert_true(_near(xf.affine_inverse() * (view * 0.5), w, 1.0), "tela → mundo (mouse) volta ao alvo")
	# Zoom do 2D: 1 px de tela da projeção vira 0,8 px.
	assert_true(_near(xf.basis_xform(Vector2(16, 0)), Vector2(16, 8) * 0.8))
