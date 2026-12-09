extends "res://tests/test_case.gd"
## Percepção dos infectados e gatilho do modo turno (GDD 4.4; combate-turnos.md 1).


func test_notice_radius_lit_and_dark() -> void:
	assert_eq(Perception.notice_radius(true), 64.0)
	assert_eq(Perception.notice_radius(false), 36.0)
	assert_eq(Perception.notice_radius(true, false), 48.0, "de dia percebe menos")


func test_notices_by_proximity_needs_los() -> void:
	assert_true(Perception.notices(60.0, true, false, true), "64 px com lanterna")
	assert_false(Perception.notices(60.0, false, false, true), "lanterna desligada: só 36 px")
	assert_true(Perception.notices(30.0, false, false, true))
	assert_false(Perception.notices(30.0, true, false, false), "parede no meio")


func test_notices_flashlight_on_them_far() -> void:
	assert_true(Perception.notices(200.0, true, true, true), "lanterna apontada nele")
	assert_false(Perception.notices(200.0, false, true, true), "desligada não conta")


func test_flashlight_cone() -> void:
	var o := Vector2.ZERO
	assert_true(Perception.in_cone(o, 0.0, Vector2(200, 0)))
	assert_false(Perception.in_cone(o, 0.0, Vector2(220, 0)), "além de 210 px")
	assert_false(Perception.in_cone(o, 0.0, Vector2(0, 100)), "fora do ângulo")
	assert_false(Perception.in_cone(o, 0.0, Vector2(-100, 0)), "atrás")
	assert_true(Perception.in_cone(o, PI, Vector2(-100, 5)), "virado para trás")


func test_hears_noise_radius() -> void:
	assert_true(Perception.hears(84.0, NoiseEmitter.RUN_STEP_PX))
	assert_false(Perception.hears(90.0, NoiseEmitter.RUN_STEP_PX))
	assert_true(Perception.hears(199.0, NoiseEmitter.SHOT_PX))


func test_turn_trigger_and_chase_band() -> void:
	Perception.configure(CombatData.load_default().get("encounter", {}))
	assert_eq(Perception.trigger_px, 180.0, "T-035: turno abre a 180 px (JSON)")
	assert_eq(Perception.join_px, 200.0)
	assert_true(Perception.triggers_turn(true, 180.0, true))
	assert_false(Perception.triggers_turn(true, 181.0, true), "entre 180 e 200: perseguição em tempo real")
	assert_false(Perception.triggers_turn(true, 50.0, false), "sem linha de visão")
	assert_false(Perception.triggers_turn(false, 50.0, true), "não alerta")
	assert_true(Perception.is_chase_range(190.0))
	assert_false(Perception.is_chase_range(150.0))
	assert_true(Perception.joins_encounter(true, 200.0))
	assert_false(Perception.joins_encounter(true, 201.0))
	assert_false(Perception.joins_encounter(false, 50.0))
	assert_eq(CombatRules.band(Perception.trigger_px), CombatRules.BAND_FAR, "abre a Longe")


func test_configure_fallbacks() -> void:
	Perception.configure({})
	assert_eq(Perception.trigger_px, Perception.DEFAULT_TRIGGER_PX)
	assert_eq(Perception.join_px, Perception.DEFAULT_JOIN_PX)
	Perception.configure({"trigger_px": 150, "join_px": 120})
	assert_eq(Perception.join_px, 150.0, "join nunca abaixo do gatilho")
	Perception.configure(CombatData.load_default().get("encounter", {}))


## Comum a 180 px: leva ≥3 rodadas avançando antes de agarrar (T-035: 4; antes, a 110 px, 2).
func test_common_takes_three_or_more_turns_to_reach() -> void:
	var data := CombatData.load_default()
	var common: Dictionary = data["enemies"]["common"]
	var rng := RandomNumberGenerator.new()
	var dist := float(data["encounter"]["trigger_px"])
	var rounds := 0
	for i in 20:
		var it := CombatRules.enemy_intent(common, dist, {"round": i + 1}, rng)
		if it.action == &"grab" or it.action == &"attack":
			break
		rounds += 1
		dist -= float(it.move_px)
	assert_true(rounds >= 3, "rodadas até chegar: %d" % rounds)
	assert_eq(rounds, 4)
	assert_true(float(data["weapons"]["revolver"]["range_px"]) >= Perception.trigger_px, "revólver alcança no gatilho")


func test_keeps_track_in_dark_only_close() -> void:
	assert_true(Perception.keeps_track(100.0, true, false))
	assert_false(Perception.keeps_track(150.0, true, false), "no escuro e longe: perde")
	assert_true(Perception.keeps_track(150.0, true, true), "jogador iluminado")
	assert_false(Perception.keeps_track(50.0, false, true))


func test_infected_hears_and_investigates() -> void:
	var e := Infected.new()
	e.position = Vector2(100, 0)
	e._ready()  # fora da árvore (o runner não roda quadros)
	assert_false(e.is_alert())
	e.hear(Vector2(0, 0), 85.0, null)
	assert_false(e.is_alert(), "fora do raio")
	e.hear(Vector2(20, 0), 85.0, null)
	assert_true(e.is_alert())
	assert_eq(e.target_point, Vector2(20, 0))
	e.free()


func test_runner_screams_when_hearing() -> void:
	var e := Infected.new()
	e.kind = &"runner"
	e._ready()  # fora da árvore (o runner não roda quadros)
	assert_eq(e.state, Infected.State.IDLE, "corredor parado até ouvir")
	e.hear(Vector2(10, 0), 200.0, null)
	assert_true(e.screamed)
	assert_eq(e.state, Infected.State.SCREAM)
	e.free()


func test_test_room_scene_loads() -> void:
	var scene: PackedScene = load("res://src/match/test_room.tscn")
	assert_not_null(scene)
	var room := scene.instantiate()
	assert_not_null(room.get_node_or_null("TurnController"))
	assert_not_null(room.get_node_or_null("Actors/Player"))
	assert_true(room.get_node("Actors").get_child_count() >= 5, "jogador + 4 infectados")
	room.free()
