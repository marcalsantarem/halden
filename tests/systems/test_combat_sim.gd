extends "res://tests/test_case.gd"
## Simulador de equilíbrio (T-027): determinístico com semente e coerente com as regras.

const CombatSim := preload("res://src/systems/sim/combat_sim.gd")
const SEED := 20261210
const FULL := {loaded = 6, reserve = 30, bandage = 3, medkit = 1}


func test_same_seed_same_result() -> void:
	var a: Dictionary = CombatSim.new({}, SEED).batch(50, ["common", "common"], FULL)
	var b: Dictionary = CombatSim.new({}, SEED).batch(50, ["common", "common"], FULL)
	assert_eq(a, b)
	var c: Dictionary = CombatSim.new({}, SEED).run_act([{enemies = ["common"], revolver = true}], {ammo = 12})
	var d: Dictionary = CombatSim.new({}, SEED).run_act([{enemies = ["common"], revolver = true}], {ammo = 12})
	assert_eq(c, d)


func test_one_common_with_revolver() -> void:
	var r: Dictionary = CombatSim.new({}, SEED).batch(100, ["common"], FULL)
	assert_true(r.win_pct >= 95.0, "vitória %.1f" % r.win_pct)
	assert_true(r.shots >= 3.0 and r.shots <= 8.0, "balas %.2f" % r.shots)
	assert_eq(r.win_pct + r.dead_pct + r.timeout_pct, 100.0)


func test_knife_spends_no_ammo() -> void:
	var r: Dictionary = CombatSim.new({}, SEED).batch(50, ["common"], {})
	assert_eq(r.shots, 0.0)
	assert_true(r.hp_lost > 0.0, "faca leva o agarrão")


func test_spared_incubating_calms_down() -> void:
	var r: Dictionary = CombatSim.new({}, SEED).batch(10, ["incubating"], FULL, {spare_stage1 = true})
	assert_eq(r.win_pct, 100.0)
	assert_eq(r.hp_lost, 0.0)
	assert_eq(r.shots, 0.0)


func test_act_carries_resources() -> void:
	var sim := CombatSim.new({}, SEED)
	var r: Dictionary = sim.run_act([{enemies = ["common"], revolver = true}, {enemies = ["common"]}],
			{ammo = 36, bandage = 1, medkit = 0})
	assert_eq(r.ammo_left, 36 - int(r.shots))
	assert_true(r.encounters >= 1)
