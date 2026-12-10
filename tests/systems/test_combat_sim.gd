extends "res://tests/test_case.gd"
## Simulador de equilíbrio (T-027): determinístico com semente e coerente com as regras.

const CombatSim := preload("res://src/systems/sim/combat_sim.gd")
const SEED := 20261210
const FULL := {loaded = 6, reserve = 30, bandage = 3, medkit = 1}


func test_same_seed_same_result() -> void:
	var a: Dictionary = CombatSim.new({}, SEED).batch(50, ["common", "common"], FULL)
	var b: Dictionary = CombatSim.new({}, SEED).batch(50, ["common", "common"], FULL)
	assert_eq(a, b)
	var c: Dictionary = CombatSim.new({}, SEED).run_act([{enemies = ["common"], pistol = true}], {ammo = 12})
	var d: Dictionary = CombatSim.new({}, SEED).run_act([{enemies = ["common"], pistol = true}], {ammo = 12})
	assert_eq(c, d)


func test_one_common_with_pistol() -> void:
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
	var r: Dictionary = sim.run_act([{enemies = ["common"], pistol = true}, {enemies = ["common"]}],
			{ammo = 36, bandage = 1, medkit = 0})
	assert_eq(r.ammo_left, 36 - int(r.shots))
	assert_true(r.encounters >= 1)


func test_crowbar_first_policy() -> void:
	# Decisão 29: pé de cabra empurra para fora do Perto e solta o agarrão; sem bala nem contra-ataque.
	var r: Dictionary = CombatSim.new({}, SEED).batch(100, ["common"], {gun = "", melee = "crowbar"},
			{melee_first = true})
	assert_true(r.win_pct >= 95.0, "vitória %.1f" % r.win_pct)
	assert_eq(r.shots, 0.0)
	assert_eq(r.counters, 0.0)
	assert_true(r.swings >= 3.0, "3 golpes de 10 no comum (30): %.2f" % r.swings)
	assert_true(r.hp_lost < 25.0, "vida perdida %.1f" % r.hp_lost)


func test_knife_exposes() -> void:
	var r: Dictionary = CombatSim.new({}, SEED).batch(100, ["common"], {gun = "", melee = "knife"},
			{melee_first = true})
	assert_true(r.counters > 0.0, "faca leva contra-ataque")
	assert_true(r.swings < 3.0, "2 golpes de 15: %.2f" % r.swings)
	var bar: Dictionary = CombatSim.new({}, SEED).batch(100, ["common"], {gun = "", melee = "crowbar"},
			{melee_first = true})
	assert_true(r.hp_lost > bar.hp_lost, "faca expõe mais que o pé de cabra")


func test_act_crowbar_before_pistol() -> void:
	var sim := CombatSim.new({}, SEED)
	var r: Dictionary = sim.run_act([{enemies = ["incubating"], opts = {agitation = 3, no_calm = true}},
			{enemies = ["common"], pistol = true}], {ammo = 12, weapons = {crowbar = "forest"}},
			65, {melee_first = true})
	assert_true(r.swings > 0, "posto: pé de cabra")
	assert_eq(r.ammo_left, 12 - int(r.shots))
