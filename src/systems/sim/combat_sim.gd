extends RefCounted
## Simulador de equilíbrio (T-027), sem tela. Usa CombatRules e data/combate_ato1.json.
## Modelo 1D: cada infectado tem só a distância ao jogador (px). Modo simples (sem Mirar),
## alvo iluminado (lanterna automática), encontro de Contato a trigger_px. Sem reforços pelo barulho.
## Política do jogador: agarrado → empurra (sem fôlego: ataca quem agarra); vida < heal_below →
## cura (curativo antes do kit); senão ataca o mais perto com revólver (recarga automática com
## tambor vazio); sem bala → faca a Perto; sem nada a fazer → espera. Não ataca estágio 1 se
## spare_stage1 (deixa a calma automática agir).

const MAX_ROUNDS := 40

var data: Dictionary
var rng := RandomNumberGenerator.new()


func _init(p_data: Dictionary = {}, seed_value := 1) -> void:
	data = p_data if not p_data.is_empty() else CombatData.load_default()
	rng.seed = seed_value


## Estado do jogador. ammo_loaded/ammo_reserve, bandage, medkit, hp.
func new_player(loaded: int, reserve: int, bandage: int, medkit: int, hp := -1) -> Dictionary:
	var p: Dictionary = data["player"]
	return {
		hp = int(p["hp"]) if hp < 0 else hp, max_hp = int(p["hp"]), stamina = int(p["stamina"]),
		mag = loaded, reserve = reserve, bandage = bandage, medkit = medkit,
	}


## Um encontro. enemies: Array de ids (ex.: ["common", "runner"]). opts: heal_below (50),
## spare_stage1 (false), agitation (estágio 1, padrão do JSON), no_calm (sem calma automática),
## shoot_grabber (agarrado com bala: atira à queima-roupa em vez de empurrar).
## Devolve {result: win/dead/timeout, rounds, hp_lost, shots, heals, hits_taken}. Altera player.
func run_encounter(player: Dictionary, enemy_ids: Array, opts := {}) -> Dictionary:
	var enc: Dictionary = data["encounter"]
	var heal_below := int(opts.get("heal_below", 50))
	var spare_stage1 := bool(opts.get("spare_stage1", false))
	var calm := not bool(opts.get("no_calm", false))  # posto: o homem perde o controle por roteiro
	var shoot_grabber := bool(opts.get("shoot_grabber", false))
	var enemies: Array = []
	for i in enemy_ids.size():
		var e: Dictionary = data["enemies"][enemy_ids[i]]
		enemies.append({
			uid = i, id = enemy_ids[i], stats = e, hp = int(e["hp"]),
			dist = minf(float(enc["trigger_px"]) + i * float(enc["spacing_px"]), float(enc["join_px"])),
			stunned = 0, turn_round = 0, last_action = &"", shot = false, first_done = false,
			agitation = int(opts.get("agitation", e.get("agitation_start", 2))),
		})
	var out := {result = &"timeout", rounds = 0, hp_lost = 0, shots = 0, heals = 0}
	var hp_start: int = player.hp
	var grabber := -1  # uid de quem agarra
	for r in MAX_ROUNDS:
		out.rounds = r + 1
		# --- Vez do jogador ---
		var spent_stamina := false
		var hostile := {}  # uid → true
		var act := _choose(player, enemies, grabber, heal_below, spare_stage1, shoot_grabber)
		match act.action:
			&"push":
				var t: Dictionary = act.target
				player.stamina -= int(data["weapons"]["push"].get("stamina_cost", 1))
				spent_stamina = true
				t.dist += float(data["weapons"]["push"].get("push_px", 56))
				t.stunned = int(t.stats.get("push_stun", 1))
				hostile[t.uid] = true
				if grabber == t.uid:
					grabber = -1
			&"reload":
				var n := mini(int(data["weapons"]["revolver"]["reload_per_round"]), mini(
						int(data["weapons"]["revolver"]["capacity"]) - player.mag, player.reserve))
				player.mag += n
				player.reserve -= n
			&"shoot", &"knife":
				var t: Dictionary = act.target
				var w: Dictionary = data["weapons"]["revolver" if act.action == &"shoot" else "knife"]
				if act.action == &"shoot":
					player.mag -= int(w.get("ammo_cost", 1))
					out.shots += 1
				var b := CombatRules.band(t.dist)
				var chance := CombatRules.hit_chance(b, false, int(data["player"].get("aim_level", 0)),
						false, CombatRules.shaky(player.hp))
				t.shot = true
				hostile[t.uid] = true
				if CombatRules.roll_hit(chance, rng):
					t.hp -= CombatRules.damage(w, b)
					if t.hp <= 0:
						_remove(enemies, t.uid)
						if grabber == t.uid:
							grabber = -1
					elif float(w.get("knockback_px", 0)) > 0.0 and bool(t.stats.get("shot_knockback", true)):
						t.dist += float(w["knockback_px"])
			&"heal":
				var item: StringName = act.item
				player[item] -= 1
				player.hp = CombatRules.heal(player.hp, player.max_hp,
						CombatRules.heal_amount(data["items"], item))
				out.heals += 1
		if grabber >= 0 and act.action != &"push" and not (act.action in [&"shoot", &"knife"] and act.target.uid == grabber):
			player.hp -= CombatRules.GRAB_PENALTY
		if player.hp <= 0:
			out.result = &"dead"
			break
		if not spent_stamina:
			player.stamina = mini(int(data["player"]["stamina"]), player.stamina + int(data["player"].get("stamina_regen", 1)))
		if enemies.is_empty():
			out.result = &"win"
			break
		# --- Vez dos infectados, do mais perto ao mais longe ---
		enemies.sort_custom(func(a, b): return a.dist < b.dist)
		for e in enemies.duplicate():
			var ctx := {round = e.turn_round + 1, stunned = e.stunned, last_action = e.last_action,
				agitation = e.agitation, awake = true, first_attack_done = e.first_done}
			var intent := CombatRules.enemy_intent(e.stats, e.dist, ctx, rng)
			e.turn_round += 1
			if e.stunned > 0:
				e.stunned -= 1
			match intent.action:
				&"advance", &"attack", &"grab":
					e.dist = maxf(0.0, e.dist - float(intent.move_px))
					if intent.action != &"advance":
						player.hp -= int(intent.damage)
						e.first_done = true
						if intent.action == &"grab" and player.hp > 0:
							grabber = e.uid
				&"leap_back":
					e.dist += float(intent.move_px)
				&"sit":
					_remove(enemies, e.uid)
			e.last_action = intent.action
			if player.hp <= 0:
				break
		if player.hp <= 0:
			out.result = &"dead"
			break
		# Calma automática (simples): estágio 1 não atacado nesta rodada nem antes perde 1 de agitação.
		for e in enemies:
			if calm and int(e.stats.get("stage", 2)) == 1 and not hostile.has(e.uid) and not e.shot:
				e.agitation = CombatRules.calm_step(e.agitation, &"talk")
		# Quem passa de join_px sai da luta.
		for e in enemies.duplicate():
			if e.dist > float(enc["join_px"]):
				_remove(enemies, e.uid)
		if enemies.is_empty():
			out.result = &"win"
			break
	out.hp_lost = maxi(0, hp_start - maxi(player.hp, 0))
	return out


func _choose(player: Dictionary, enemies: Array, grabber: int, heal_below: int, spare_stage1: bool,
		shoot_grabber: bool) -> Dictionary:
	if grabber >= 0:
		var g: Dictionary = _find(enemies, grabber)
		if shoot_grabber and player.mag > 0:
			return {action = &"shoot", target = g}
		if player.stamina >= int(data["weapons"]["push"].get("stamina_cost", 1)):
			return {action = &"push", target = g}
		return {action = &"shoot" if player.mag > 0 else &"knife", target = g}
	if player.hp < heal_below:
		if player.bandage > 0:
			return {action = &"heal", item = &"bandage"}
		if player.medkit > 0:
			return {action = &"heal", item = &"medkit"}
	var targets: Array = []
	for e in enemies:
		if spare_stage1 and int(e.stats.get("stage", 2)) == 1 and not e.shot:
			continue
		targets.append(e)
	if targets.is_empty():
		return {action = &"wait"}
	targets.sort_custom(func(a, b): return a.dist < b.dist)
	var t: Dictionary = targets[0]
	if player.mag > 0 and CombatRules.band(t.dist) >= 0:
		return {action = &"shoot", target = t}
	if player.mag <= 0 and player.reserve > 0:
		return {action = &"reload"}
	if CombatRules.band(t.dist) == CombatRules.BAND_NEAR:
		return {action = &"knife", target = t}
	return {action = &"wait"}


## Roda n encontros iguais com recursos novos a cada vez. loadout: {loaded, reserve, bandage, medkit}.
func batch(n: int, enemy_ids: Array, loadout: Dictionary, opts := {}) -> Dictionary:
	var agg := _agg()
	for i in n:
		var p := new_player(int(loadout.get("loaded", 0)), int(loadout.get("reserve", 0)),
				int(loadout.get("bandage", 0)), int(loadout.get("medkit", 0)))
		_add(agg, run_encounter(p, enemy_ids, opts))
	return _finish(agg, n)


## Ato I inteiro em sequência: vida, balas e curas passam de um encontro ao outro. Entre encontros
## cura fora da luta (grátis) se vida < heal_between; recarrega o tambor fora da luta.
## plan: Array de {enemies, opts?, revolver?}. Encontros antes de "revolver": true são só com faca.
func run_act(plan: Array, supply: Dictionary, heal_between := 65, extra := {}) -> Dictionary:
	var p := new_player(0, 0, int(supply.get("bandage", 0)), int(supply.get("medkit", 0)))
	var ammo := int(supply.get("ammo", 0))
	var res := {result = &"win", hp_lost = 0, shots = 0, heals = 0, rounds = 0, dry_at = -1, encounters = 0}
	for i in plan.size():
		var step: Dictionary = plan[i]
		if bool(step.get("revolver", false)) and ammo > 0:
			var cap := int(data["weapons"]["revolver"]["capacity"])
			p.mag = mini(cap, ammo)
			p.reserve = ammo - p.mag
			ammo = 0
		# Fora da luta: recarrega e cura.
		var fill := mini(int(data["weapons"]["revolver"]["capacity"]) - p.mag, p.reserve)
		p.mag += fill
		p.reserve -= fill
		while p.hp < heal_between and (p.bandage > 0 or p.medkit > 0):
			var item := &"bandage" if p.bandage > 0 else &"medkit"
			p[item] -= 1
			p.hp = CombatRules.heal(p.hp, p.max_hp, CombatRules.heal_amount(data["items"], item))
			res.heals += 1
		p.stamina = int(data["player"]["stamina"])
		var o: Dictionary = step.get("opts", {}).duplicate()
		o.merge(extra)
		var r := run_encounter(p, step["enemies"], o)
		res.hp_lost += r.hp_lost
		res.shots += r.shots
		res.heals += r.heals
		res.rounds += r.rounds
		res.encounters = i + 1
		if res.dry_at < 0 and r.shots > 0 and p.mag + p.reserve <= 0:
			res.dry_at = i + 1  # encontro em que a bala acabou
		if r.result != &"win":
			res.result = r.result
			break
	res.ammo_left = p.mag + p.reserve
	res.bandage_left = p.bandage
	res.medkit_left = p.medkit
	res.hp_end = maxi(p.hp, 0)
	return res


func _find(enemies: Array, uid: int) -> Dictionary:
	for e in enemies:
		if e.uid == uid:
			return e
	return {}


func _remove(enemies: Array, uid: int) -> void:
	for i in enemies.size():
		if enemies[i].uid == uid:
			enemies.remove_at(i)
			return


func _agg() -> Dictionary:
	return {win = 0, dead = 0, timeout = 0, hp_lost = 0, shots = 0, heals = 0, rounds = 0,
		rounds_max = 0, shots_max = 0}


func _add(agg: Dictionary, r: Dictionary) -> void:
	agg[String(r.result)] += 1
	agg.hp_lost += r.hp_lost
	agg.shots += r.shots
	agg.heals += r.heals
	agg.rounds += r.rounds
	agg.rounds_max = maxi(agg.rounds_max, r.rounds)
	agg.shots_max = maxi(agg.shots_max, r.shots)


func _finish(agg: Dictionary, n: int) -> Dictionary:
	var f := float(maxi(n, 1))
	return {n = n, win_pct = 100.0 * agg.win / f, dead_pct = 100.0 * agg.dead / f,
		timeout_pct = 100.0 * agg.timeout / f, hp_lost = agg.hp_lost / f, shots = agg.shots / f,
		heals = agg.heals / f, rounds = agg.rounds / f, rounds_max = agg.rounds_max, shots_max = agg.shots_max}
