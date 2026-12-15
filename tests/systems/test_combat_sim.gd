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


func test_act_gain_and_loot_only_steps() -> void:
	# T-115: itens achados no caminho (gain) entram antes do encontro; passo sem inimigos só coleta.
	var sim := CombatSim.new({}, SEED)
	var r: Dictionary = sim.run_act([{enemies = [], pistol = true, gain = {bandage = 1}},
			{enemies = [], gain = {ammo = 4, medkit = 1}}], {ammo = 7})
	assert_eq(r.result, &"win")
	assert_eq(r.shots, 0)
	assert_eq(r.ammo_left, 11)
	assert_eq(r.bandage_left, 1)
	assert_eq(r.medkit_left, 1)
	assert_eq(r.encounters, 2)


func test_wounded_uses_base_stats() -> void:
	# Ferido do posto: "base": "incubating" (20 de vida), agitação 3, só pé de cabra.
	var r: Dictionary = CombatSim.new({}, SEED).batch(100, ["ferido"], {gun = "", melee = "crowbar"},
			{no_calm = true, melee_first = true})
	assert_true(r.win_pct >= 95.0, "vitória %.1f" % r.win_pct)
	assert_true(r.swings >= 2.0, "2 golpes de 10: %.2f" % r.swings)


func test_act1_m6_street_group() -> void:
	# T-115: grupo de 3 comuns com as 7 balas da viatura, atirando primeiro: morte ≤ 25%.
	var r: Dictionary = CombatSim.new({}, SEED).batch(400, ["common", "common", "common"],
			{loaded = 6, reserve = 1, bandage = 1, melee = "crowbar"})
	assert_true(r.dead_pct <= 25.0, "morte %.1f" % r.dead_pct)
	assert_true(r.shots <= 7.0)


func test_act2_knife_surprise_saves_ammo() -> void:
	# T-132: golpe de surpresa derruba o comum sozinho quase sempre, sem bala e com pouca vida.
	var sim := CombatSim.new(CombatData.load_act2(), SEED)
	var k := {gun = "", melee = "knife"}
	var s: Dictionary = sim.batch(400, ["common"], k, {melee_first = true, surprise = true})
	var c: Dictionary = sim.batch(400, ["common"], k, {melee_first = true})
	assert_true(s.win_pct >= 95.0, "vitória %.1f" % s.win_pct)
	assert_eq(s.shots, 0.0)
	assert_true(s.swings < 2.0, "golpes %.2f" % s.swings)
	assert_true(s.hp_lost < 12.0, "vida perdida %.1f" % s.hp_lost)
	assert_true(c.hp_lost > s.hp_lost * 2.0, "sem surpresa a faca expõe: %.1f" % c.hp_lost)


func test_act2_knife_not_better_than_sneaking_past_group() -> void:
	# T-132: contra o grupo de 3, a faca não resolve: contornar (0 de vida) segue melhor.
	var sim := CombatSim.new(CombatData.load_act2(), SEED)
	var three := ["common", "common", "common"]
	var r: Dictionary = sim.batch(400, three, {gun = "", melee = "knife"}, {melee_first = true, surprise = true})
	assert_true(r.dead_pct >= 40.0, "morte %.1f" % r.dead_pct)
	var kit := {loaded = 6, reserve = 12, bandage = 2}
	var shoot: Dictionary = sim.batch(400, three, kit.merged({melee = "crowbar"}))
	var mix: Dictionary = sim.batch(400, three, kit.merged({melee = "knife"}), {surprise = true})
	assert_true(mix.shots < shoot.shots, "faca poupa bala: %.2f < %.2f" % [mix.shots, shoot.shots])
	assert_true(mix.hp_lost >= 25.0, "mas cobra vida: %.1f" % mix.hp_lost)


func test_surprise_without_melee_is_contact() -> void:
	var sim := CombatSim.new(CombatData.load_act2(), SEED)
	var a: Dictionary = sim.batch(50, ["common"], {loaded = 6, reserve = 6, melee = ""}, {surprise = true})
	assert_eq(a.swings, 0.0)
	assert_true(a.rounds >= 3.0, "começa a trigger_px: %.2f" % a.rounds)
