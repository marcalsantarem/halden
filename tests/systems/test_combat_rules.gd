extends "res://tests/test_case.gd"
## Regras do combate por turnos (T-003). RNG com semente fixa.

const SEED := 20261209


func _rng(seed_value := SEED) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _enemy(id: String) -> Dictionary:
	return CombatData.load_default()["enemies"][id]


func _intent(id: String, dist: float, ctx := {}, rng: RandomNumberGenerator = null) -> Dictionary:
	return CombatRules.enemy_intent(_enemy(id), dist, ctx, rng if rng else _rng())


# --- Faixas e início ---

func test_band_limits() -> void:
	assert_eq(CombatRules.band(0.0), CombatRules.BAND_NEAR)
	assert_eq(CombatRules.band(40.0), CombatRules.BAND_NEAR)
	assert_eq(CombatRules.band(40.1), CombatRules.BAND_MID)
	assert_eq(CombatRules.band(110.0), CombatRules.BAND_MID)
	assert_eq(CombatRules.band(110.1), CombatRules.BAND_FAR)
	assert_eq(CombatRules.band(200.0), CombatRules.BAND_FAR)
	assert_eq(CombatRules.band(200.1), -1)


func test_encounter_start() -> void:
	assert_eq(CombatRules.encounter_start(true, false, false, true), &"contact")
	assert_eq(CombatRules.encounter_start(false, false, false, true), &"ambush", "no escuro")
	assert_eq(CombatRules.encounter_start(true, true, false, true), &"ambush", "correndo")
	assert_eq(CombatRules.encounter_start(true, false, true, true), &"ambush", "fora da visão")
	assert_eq(CombatRules.encounter_start(false, true, true, false), &"surprise", "alvo não alerta")


# --- Acerto, cores e dano ---

func test_hit_chance_formula() -> void:
	assert_eq(CombatRules.hit_chance(CombatRules.BAND_NEAR, false, 0, false, false), 85)
	assert_eq(CombatRules.hit_chance(CombatRules.BAND_MID, false, 0, false, false), 65)
	assert_eq(CombatRules.hit_chance(CombatRules.BAND_FAR, false, 0, false, false), 40)
	assert_eq(CombatRules.hit_chance(CombatRules.BAND_MID, true, 0, false, false), 85, "mirou")
	assert_eq(CombatRules.hit_chance(CombatRules.BAND_MID, false, 3, false, false), 80, "Mira 3")
	assert_eq(CombatRules.hit_chance(CombatRules.BAND_MID, false, 9, false, false), 80, "Mira limitada a 3")
	assert_eq(CombatRules.hit_chance(CombatRules.BAND_FAR, false, 0, true, false), 15, "escuro")
	assert_eq(CombatRules.hit_chance(CombatRules.BAND_MID, false, 0, false, true), 50, "tremendo")
	assert_eq(CombatRules.hit_chance(-1, true, 3, false, false), 0, "fora de alcance")


func test_hit_chance_clamped_5_to_95() -> void:
	assert_eq(CombatRules.hit_chance(CombatRules.BAND_FAR, false, 0, true, true), 5)
	assert_eq(CombatRules.hit_chance(CombatRules.BAND_NEAR, true, 3, false, false), 95)
	assert_eq(CombatRules.hit_chance(CombatRules.BAND_NEAR, true, 0, false, false), 95)


func test_shaky_below_35() -> void:
	assert_true(CombatRules.shaky(34))
	assert_false(CombatRules.shaky(35))


func test_hit_tier_limits() -> void:
	assert_eq(CombatRules.hit_tier(95), &"firm")
	assert_eq(CombatRules.hit_tier(75), &"firm")
	assert_eq(CombatRules.hit_tier(74), &"uncertain")
	assert_eq(CombatRules.hit_tier(50), &"uncertain")
	assert_eq(CombatRules.hit_tier(49), &"hard")
	assert_eq(CombatRules.hit_tier(5), &"hard")


func test_roll_hit_bounds_and_rate() -> void:
	var rng := _rng()
	var always := true
	var never := false
	for i in 200:
		always = always and CombatRules.roll_hit(100, rng)
		never = never or CombatRules.roll_hit(0, rng)
	assert_true(always, "100% sempre acerta")
	assert_false(never, "0% nunca acerta")
	var hits95 := 0
	var hits5 := 0
	for i in 2000:
		hits95 += int(CombatRules.roll_hit(95, rng))
		hits5 += int(CombatRules.roll_hit(5, rng))
	assert_true(hits95 > 1840 and hits95 < 1960, "95%%: %d/2000" % hits95)
	assert_true(hits5 > 50 and hits5 < 150, "5%%: %d/2000" % hits5)


func test_roll_hit_same_seed_same_result() -> void:
	var a := _rng()
	var b := _rng()
	for i in 50:
		assert_eq(CombatRules.roll_hit(65, a), CombatRules.roll_hit(65, b))


func test_damage_pistol_near_and_push() -> void:
	var w: Dictionary = CombatData.load_default()["weapons"]
	assert_eq(CombatRules.damage(w["pistol"], CombatRules.BAND_NEAR), 23, "queima-roupa ×1,5 (22,5 arredonda)")
	assert_eq(CombatRules.damage(w["pistol"], CombatRules.BAND_MID), 15)
	assert_eq(CombatRules.damage(w["pistol"], CombatRules.BAND_FAR), 15)
	assert_eq(CombatRules.damage(w["pistol"], -1), 0)
	assert_eq(CombatRules.damage(w["push"], CombatRules.BAND_NEAR), 0)


# --- Padrões dos inimigos ---

func test_stunned_enemy_idles() -> void:
	assert_eq(_intent("common", 20.0, {stunned = 1})["action"], &"idle")
	assert_eq(_intent("runner", 20.0, {round = 3, stunned = 2})["action"], &"idle")


func test_common_advances_and_grabs() -> void:
	var i := _intent("common", 200.0)
	assert_eq(i["action"], &"advance")
	assert_eq(i["move_px"], 40.0)
	assert_eq(i["target"], &"player")
	assert_eq(_intent("common", 60.0)["move_px"], 36.0, "para em CONTACT_PX")
	i = _intent("common", 30.0)
	assert_eq(i["action"], &"grab")
	assert_eq(i["damage"], 15)


func test_common_reaches_in_about_4_rounds() -> void:
	var dist := 200.0
	var rounds := 0
	while CombatRules.band(dist) != CombatRules.BAND_NEAR:
		dist -= _intent("common", dist)["move_px"]
		rounds += 1
	assert_eq(rounds, 4)


func test_common_ambush_grabs_on_arrival() -> void:
	var i := _intent("common", 70.0, {ambush = true})
	assert_eq(i["action"], &"grab")
	assert_eq(i["move_px"], 40.0)
	assert_eq(_intent("common", 70.0)["action"], &"advance", "sem emboscada só anda")


func test_common_turns_to_louder_noise() -> void:
	var i := _intent("common", 100.0, {louder_noise_dist = 25.0})
	assert_eq(i["action"], &"advance")
	assert_eq(i["target"], &"noise")
	assert_eq(i["move_px"], 25.0)
	assert_eq(_intent("common", 30.0, {louder_noise_dist = 25.0})["action"], &"grab", "a Perto segue agarrando")


func test_incubating_pattern() -> void:
	assert_eq(_intent("incubating", 30.0, {agitation = 0})["action"], &"sit")
	var i := _intent("incubating", 30.0, {agitation = 3, round = 1})
	assert_eq(i["action"], &"attack")
	assert_eq(i["damage"], 10)
	assert_eq(_intent("incubating", 100.0, {agitation = 3})["move_px"], 50.0)
	assert_eq(_intent("incubating", 30.0, {round = 1})["action"], &"hesitate", "começa em 2: hesita")
	assert_eq(_intent("incubating", 30.0, {agitation = 1, round = 2})["action"], &"attack")
	assert_eq(_intent("incubating", 100.0, {agitation = 2, round = 3})["action"], &"hesitate")
	assert_eq(_intent("incubating", 100.0, {agitation = 2, round = 4})["action"], &"advance")


func test_crouched_pattern() -> void:
	assert_eq(_intent("crouched", 100.0)["action"], &"idle", "comendo, fora da luta")
	var i := _intent("crouched", 100.0, {shot_near = true})
	assert_eq(i["action"], &"attack", "acorda e dá o bote a Médio")
	assert_eq(i["damage"], 20)
	assert_eq(i["move_px"], 76.0)
	assert_eq(_intent("crouched", 30.0)["action"], &"attack", "jogador a Perto acorda")
	i = _intent("crouched", 150.0, {lit = true})
	assert_eq(i["action"], &"advance", "acordado a Longe só anda")
	assert_eq(i["move_px"], 50.0)
	i = _intent("crouched", 30.0, {awake = true, first_attack_done = true})
	assert_eq(i["damage"], 15)
	assert_eq(_intent("crouched", 150.0, {awake = true})["move_px"], 50.0)


func test_runner_cycle() -> void:
	assert_eq(_intent("runner", 150.0, {round = 1})["action"], &"scream")
	var i := _intent("runner", 150.0, {round = 2})
	assert_eq(i["action"], &"advance")
	assert_eq(i["move_px"], 110.0)
	i = _intent("runner", 30.0, {round = 3, last_action = &"advance"})
	assert_eq(i["action"], &"attack")
	assert_eq(i["damage"], 12)
	i = _intent("runner", 24.0, {round = 4, last_action = &"attack"})
	assert_eq(i["action"], &"leap_back")
	assert_eq(i["move_px"], 60.0)
	i = _intent("runner", 84.0, {round = 5, last_action = &"leap_back"})
	assert_eq(i["action"], &"advance")
	assert_eq(i["move_px"], 60.0)


func test_collapsed_rolls_step_with_fixed_seed() -> void:
	var rng := _rng()
	var counts := {hesitate = 0, advance = 0, attack = 0}
	for n in 3000:
		var i := _intent("collapsed", 100.0, {}, rng)
		counts[i["action"]] += 1
		if i["action"] == &"advance":
			assert_eq(i["move_px"], 40.0)
		elif i["action"] == &"attack":
			assert_eq(i["move_px"], 76.0, "salto a Médio")
			assert_eq(i["damage"], 25)
	for k in counts:
		assert_true(counts[k] > 900 and counts[k] < 1100, "%s: %d/3000" % [k, counts[k]])
	# Mesma semente, mesma sequência.
	var a := _rng(7)
	var b := _rng(7)
	for n in 20:
		assert_eq(_intent("collapsed", 30.0, {}, a)["action"], _intent("collapsed", 30.0, {}, b)["action"])


func test_collapsed_at_near_attacks_unless_spasm() -> void:
	var rng := _rng()
	for n in 100:
		var a: StringName = _intent("collapsed", 30.0, {}, rng)["action"]
		assert_true(a == &"attack" or a == &"hesitate", str(a))


# --- Ficar quieto, fugir, calmaria ---

func test_quiet_lose_track() -> void:
	var rng := _rng()
	var near := 0
	var mid := 0
	var far := 0
	for n in 2000:
		near += int(CombatRules.quiet_lose_track(CombatRules.BAND_NEAR, rng))
		mid += int(CombatRules.quiet_lose_track(CombatRules.BAND_MID, rng))
		far += int(CombatRules.quiet_lose_track(CombatRules.BAND_FAR, rng))
	assert_eq(near, 0, "a Perto nunca")
	assert_true(mid > 900 and mid < 1100, "Médio ~50%%: %d/2000" % mid)
	assert_true(far > 1520 and far < 1680, "Longe ~80%%: %d/2000" % far)
	assert_true(CombatRules.quiet_lose_track(-1, rng), "fora da luta")


func test_can_flee() -> void:
	assert_true(CombatRules.can_flee(0))
	assert_false(CombatRules.can_flee(1), "alguém a Perto")


func test_calm_step() -> void:
	assert_eq(CombatRules.calm_step(2, &"talk"), 1)
	assert_eq(CombatRules.calm_step(1, &"talk"), 0)
	assert_eq(CombatRules.calm_step(0, &"flashlight"), 0, "acalmado fica")
	assert_eq(CombatRules.calm_step(2, &"aim"), 3)
	assert_eq(CombatRules.calm_step(2, &"noise"), 3)
	assert_eq(CombatRules.calm_step(3, &"shoot"), 3, "teto 3")
	assert_eq(CombatRules.calm_step(2, &"reload"), 2, "ação neutra")


# --- Dados ---

func test_data_act1_numbers() -> void:
	var d := CombatData.load_default()
	assert_eq(d["player"]["hp"], 100)
	assert_eq(d["player"]["retreat_px"], 48)
	var rev: Dictionary = d["weapons"]["pistol"]
	assert_eq(rev["damage"], 15, "int, não float")
	assert_eq(rev["capacity"], 6)
	assert_eq(rev["reload_per_round"], 3)
	assert_eq(d["weapons"]["push"]["push_px"], 56)
	assert_eq(d["items"]["bandage"]["heal"], 35)
	assert_eq(d["items"]["medkit"]["heal"], 75)
	var hp := {incubating = 20, common = 30, crouched = 30, runner = 20, collapsed = 100}
	for id in hp:
		assert_eq(d["enemies"][id]["hp"], hp[id], id)
		assert_eq(d["enemies"][id]["pattern"], String(id), id)
	assert_eq(d["enemies"]["collapsed"]["step_options"], [0, 40, 90])
	assert_false(d["enemies"]["collapsed"]["shows_intent"])
	assert_eq(d["enemies"]["runner"]["push_stun"], 2)


func test_heal_caps_at_max() -> void:
	var items: Dictionary = CombatData.load_default()["items"]
	assert_eq(CombatRules.heal_amount(items, &"bandage"), 35)
	assert_eq(CombatRules.heal_amount(items, &"medkit"), 75)
	assert_eq(CombatRules.heal_amount(items, &"flare"), 0)
	assert_eq(CombatRules.heal(50, 100, 35), 85)
	assert_eq(CombatRules.heal(90, 100, 75), 100)
	assert_eq(CombatRules.heal(100, 100, 35), 100)


func test_melee_reach_and_damage() -> void:
	var w: Dictionary = CombatData.load_default()["weapons"]
	var knife: Dictionary = w["knife"]
	var bar: Dictionary = w["crowbar"]
	assert_true(CombatRules.is_melee(knife))
	assert_false(CombatRules.is_melee(w["pistol"]))
	assert_eq(CombatRules.reach_band(knife), CombatRules.BAND_NEAR)
	assert_eq(CombatRules.reach_band(w["pistol"]), CombatRules.BAND_FAR)
	assert_eq(CombatRules.damage(knife, CombatRules.BAND_NEAR), 15)
	assert_eq(CombatRules.damage(knife, CombatRules.BAND_MID), 0, "faca não alcança Médio")
	assert_eq(CombatRules.damage(bar, CombatRules.BAND_NEAR), 10)
	# Decisão 29: pé de cabra é o mais fraco, mas empurra para fora do Perto; faca bate mais e expõe.
	assert_true(CombatRules.damage(knife, CombatRules.BAND_NEAR) > CombatRules.damage(bar, CombatRules.BAND_NEAR))
	assert_true(float(bar["knockback_px"]) + CombatRules.CONTACT_PX > CombatRules.NEAR_PX, "golpe tira do Perto")
	assert_eq(knife.get("ammo_cost", 0), 0)
	assert_eq(CombatRules.damage(w["pistol"], CombatRules.BAND_FAR), 15, "tiro segue igual")


func test_crowbar_releases_grab_knife_counters() -> void:
	var w: Dictionary = CombatData.load_default()["weapons"]
	assert_true(CombatRules.releases_grab(w["crowbar"]))
	assert_false(CombatRules.releases_grab(w["knife"]))
	assert_false(CombatRules.releases_grab(w["pistol"]), "tiro não solta o agarrão")
	assert_eq(CombatRules.counter_chance(w["knife"]), 25)
	assert_eq(CombatRules.counter_chance(w["crowbar"]), 0)
	var rng := _rng()
	var n := 0
	for i in 1000:
		if CombatRules.roll_counter(w["knife"], true, 0, rng):
			n += 1
	assert_true(n > 180 and n < 320, "~25%%: %d" % n)
	for i in 50:
		assert_false(CombatRules.roll_counter(w["knife"], false, 0, rng), "morto não contra-ataca")
		assert_false(CombatRules.roll_counter(w["knife"], true, 1, rng), "atordoado não contra-ataca")
		assert_false(CombatRules.roll_counter(w["crowbar"], true, 0, rng))


func test_act2_knife_surprise() -> void:
	# T-132: Ato II = Ato I com combate_ato2.json por cima; o Ato I não muda.
	var a1 := CombatData.load_default()
	var a2 := CombatData.load_act2()
	assert_false(a1["weapons"]["knife"].has("surprise_multiplier"), "Ato I sem golpe de surpresa")
	assert_eq(a2["weapons"]["knife"]["surprise_multiplier"], 2)
	assert_eq(a2["weapons"]["knife"]["damage"], 15)
	assert_eq(a2["weapons"]["knife"]["noise_px"], 20)
	assert_eq(a2["weapons"]["knife"]["counter_pct"], 25)
	assert_eq(a2["weapons"]["crowbar"], a1["weapons"]["crowbar"], "pé de cabra igual")
	assert_eq(a2["weapons"]["pistol"], a1["weapons"]["pistol"])
	assert_eq(a2["enemies"], a1["enemies"])
	assert_false(a2.has("_doc"), "comentário do JSON não entra")
	var w: Dictionary = a2["weapons"]
	var near := CombatRules.BAND_NEAR
	assert_eq(CombatRules.surprise_damage(w["knife"], near), 30, "derruba o comum (30)")
	assert_eq(CombatRules.surprise_damage(a1["weapons"]["knife"], near), 15, "Ato I: dano normal")
	assert_eq(CombatRules.surprise_damage(w["crowbar"], near), 10)
	assert_eq(CombatRules.surprise_damage(w["pistol"], near), CombatRules.damage(w["pistol"], near))
	assert_eq(CombatRules.surprise_damage(w["knife"], CombatRules.BAND_MID), 0, "faca só a Perto")
	var rng := _rng()
	for i in 50:
		assert_false(CombatRules.roll_counter(w["knife"], true, 0, rng, true), "surpresa sem contra-ataque")


func test_data_overlay_keeps_base() -> void:
	var base := {a = {x = 1, y = 2}, b = 3}
	var out := CombatData.overlay(base, {a = {y = 5}, c = 4, _note = "x"})
	assert_eq(out, {a = {x = 1, y = 5}, b = 3, c = 4})
	assert_eq(base, {a = {x = 1, y = 2}, b = 3}, "base intacta")
