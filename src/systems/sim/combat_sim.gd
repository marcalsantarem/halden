extends RefCounted
## Simulador de equilíbrio (T-027, T-042), sem tela. Usa CombatRules e data/combate_ato1.json.
## Modelo 1D: cada infectado tem só a distância ao jogador (px). Modo simples (sem Mirar),
## alvo iluminado (lanterna automática), encontro de Contato a trigger_px. Sem reforços pelo barulho.
## O jogador tem uma arma de fogo (gun, padrão "pistol"; "" = nenhuma) e uma branca (melee,
## padrão "knife"; "" = nenhuma). Pé de cabra: golpe que acerta empurra e solta o agarrão.
## Faca: o golpeado pode contra-atacar na hora (counter_pct).
## Política "atira primeiro" (padrão): agarrado → golpe que solta (pé de cabra) ou empurra;
## vida < heal_below → cura (curativo antes do kit); senão atira no
## mais perto (recarga com tambor vazio); sem bala → arma branca a Perto; senão espera.
## Política "branca primeiro" (melee_first, Ato I com pé de cabra): golpeia quem está a Perto;
## atira só com 2+ infectados na luta ou sem arma branca; senão espera ele chegar.
## Não ataca estágio 1 se spare_stage1 (deixa a calma automática agir).

const MAX_ROUNDS := 40

var data: Dictionary
var rng := RandomNumberGenerator.new()


func _init(p_data: Dictionary = {}, seed_value := 1) -> void:
	data = p_data if not p_data.is_empty() else CombatData.load_default()
	rng.seed = seed_value


## Estado do jogador. ammo_loaded/ammo_reserve, bandage, medkit, hp; gun/melee: ids das armas.
func new_player(loaded: int, reserve: int, bandage: int, medkit: int, hp := -1, gun := "pistol",
		melee := "knife") -> Dictionary:
	var p: Dictionary = data["player"]
	return {
		hp = int(p["hp"]) if hp < 0 else hp, max_hp = int(p["hp"]),
		mag = loaded, reserve = reserve, bandage = bandage, medkit = medkit, gun = gun, melee = melee,
	}


## Um encontro. enemies: Array de ids (ex.: ["common", "runner"]). opts: heal_below (50),
## spare_stage1 (false), agitation (estágio 1, padrão do JSON), no_calm (sem calma automática),
## shoot_grabber (agarrado com bala: atira à queima-roupa em vez de empurrar),
## melee_first (política "branca primeiro"), surprise (T-132: o 1º infectado não está alerta e o
## jogador chega a Perto sem ser visto; a 1ª ação é um golpe de surpresa com a arma branca:
## dano × surprise_multiplier, sem contra-ataque; os outros, já alertas, ficam colados nele ou a
## others_px).
## Devolve {result: win/dead/timeout, rounds, hp_lost, shots, heals, swings, counters}. Altera player.
func run_encounter(player: Dictionary, enemy_ids: Array, opts := {}) -> Dictionary:
	var enc: Dictionary = data["encounter"]
	var heal_below := int(opts.get("heal_below", 50))
	var spare_stage1 := bool(opts.get("spare_stage1", false))
	var calm := not bool(opts.get("no_calm", false))  # posto: o homem perde o controle por roteiro
	var shoot_grabber := bool(opts.get("shoot_grabber", false))
	var melee_first := bool(opts.get("melee_first", false))
	var surprise := bool(opts.get("surprise", false)) and String(player.melee) != ""
	var enemies: Array = []
	for i in enemy_ids.size():
		var e := _stats(String(enemy_ids[i]))
		enemies.append({
			uid = i, id = enemy_ids[i], stats = e, hp = int(e["hp"]),
			dist = _start_dist(i, surprise, float(opts.get("others_px", -1.0))),
			stunned = 0, stun_round = -100, turn_round = 0, last_action = &"", shot = false, first_done = false,
			agitation = int(opts.get("agitation", e.get("agitation_start", 2))),
		})
	var out := {result = &"timeout", rounds = 0, hp_lost = 0, shots = 0, heals = 0, swings = 0, counters = 0}
	var hp_start: int = player.hp
	var grabber := -1  # uid de quem agarra
	for r in MAX_ROUNDS:
		out.rounds = r + 1
		# --- Vez do jogador ---
		var hostile := {}  # uid → true
		var act := _choose(player, enemies, grabber, heal_below, spare_stage1, shoot_grabber, melee_first)
		if surprise and r == 0:
			act = {action = &"attack", weapon = String(player.melee), target = enemies[0], surprise = true}
		var sneak := bool(act.get("surprise", false))
		match act.action:
			&"push":
				var t: Dictionary = act.target
				t.dist += float(data["weapons"]["push"].get("push_px", 56))
				# Decisão 55: atordoado na rodada anterior não é atordoado de novo (como TurnController).
				var stun := int(t.stats.get("push_stun", 1))
				if stun > 0 and t.stun_round < r - 1:
					t.stunned = maxi(t.stunned, stun)
					t.stun_round = r
				hostile[t.uid] = true
				if grabber == t.uid:
					grabber = -1
			&"reload":
				var g: Dictionary = data["weapons"][player.gun]
				var n := mini(int(g.get("reload_per_round", 3)), mini(
						int(g.get("capacity", 6)) - player.mag, player.reserve))
				player.mag += n
				player.reserve -= n
			&"attack":
				var t: Dictionary = act.target
				var w: Dictionary = data["weapons"][act.weapon]
				var melee := CombatRules.is_melee(w)
				if melee:
					out.swings += 1
				var b := CombatRules.band(t.dist)
				var chance := CombatRules.hit_chance(b, false, int(data["player"].get("aim_level", 0)),
						false, CombatRules.shaky(player.hp))
				t.shot = true
				hostile[t.uid] = true
				var alive := true
				var hit_any := false
				for k in (1 if melee else int(w.get("burst", 1))):
					if not melee:
						if player.mag <= 0:
							break
						player.mag -= int(w.get("ammo_cost", 1))
						out.shots += 1
					if CombatRules.roll_hit(chance, rng):
						hit_any = true
						t.hp -= CombatRules.surprise_damage(w, b) if sneak else CombatRules.damage(w, b)
						if t.hp <= 0:
							alive = false
							break
				if not alive:
					_remove(enemies, t.uid)
					if grabber == t.uid:
						grabber = -1
				elif hit_any:
					if float(w.get("knockback_px", 0)) > 0.0 and bool(t.stats.get("shot_knockback", true)):
						t.dist += float(w["knockback_px"])
					if grabber == t.uid and CombatRules.releases_grab(w):
						grabber = -1
				if melee and CombatRules.roll_counter(w, alive, t.stunned, rng, sneak):
					# Faca: o golpeado responde na hora (dano dele; quem agarra agarra).
					out.counters += 1
					player.hp -= int(t.stats.get("damage", 0))
					if bool(t.stats.get("grabs", false)) and player.hp > 0:
						grabber = t.uid
			&"heal":
				var item: StringName = act.item
				player[item] -= 1
				player.hp = CombatRules.heal(player.hp, player.max_hp,
						CombatRules.heal_amount(data["items"], item))
				out.heals += 1
		if grabber >= 0 and act.action != &"push" and not (act.action == &"attack" and act.target.uid == grabber):
			player.hp -= CombatRules.GRAB_PENALTY
		if player.hp <= 0:
			out.result = &"dead"
			break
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


## Distância inicial do i-ésimo infectado. Contato: trigger_px + i × spacing_px. Surpresa: o 1º a
## CONTACT_PX e os outros colados nele (+ i × spacing_px) ou a others_px (>= 0) em diante.
func _start_dist(i: int, surprise: bool, others_px: float) -> float:
	var enc: Dictionary = data["encounter"]
	var spacing := float(enc["spacing_px"])
	var d := float(enc["trigger_px"]) + i * spacing
	if surprise:
		d = CombatRules.CONTACT_PX + i * spacing
		if i > 0 and others_px >= 0.0:
			d = others_px + (i - 1) * spacing
	return minf(d, float(enc["join_px"]))


func _choose(player: Dictionary, enemies: Array, grabber: int, heal_below: int, spare_stage1: bool,
		shoot_grabber: bool, melee_first := false) -> Dictionary:
	var gun := String(player.gun)
	var melee := String(player.melee)
	var mw: Dictionary = data["weapons"].get(melee, {}) if melee != "" else {}
	var can_swing: bool = not mw.is_empty()
	if grabber >= 0:
		var g: Dictionary = _find(enemies, grabber)
		if shoot_grabber and gun != "" and player.mag > 0:
			return {action = &"attack", weapon = gun, target = g}
		if melee_first and can_swing:
			return {action = &"attack", weapon = melee, target = g}
		return {action = &"push", target = g}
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
	var near := CombatRules.band(t.dist) == CombatRules.BAND_NEAR
	var gw: Dictionary = data["weapons"].get(gun, {}) if gun != "" else {}
	var can_shoot: bool = not gw.is_empty() and player.mag > 0 and CombatRules.in_reach(gw, CombatRules.band(t.dist))
	var can_reload: bool = not gw.is_empty() and player.mag <= 0 and player.reserve > 0
	if melee_first:
		if near and can_swing:
			return {action = &"attack", weapon = melee, target = t}
		# Atira só se a arma branca não dá conta: 2+ na luta ou sem arma branca.
		if enemies.size() >= 2 or not can_swing:
			if can_shoot:
				return {action = &"attack", weapon = gun, target = t}
			if can_reload:
				return {action = &"reload"}
		return {action = &"wait"}
	if can_shoot:
		return {action = &"attack", weapon = gun, target = t}
	if can_reload:
		return {action = &"reload"}
	if near and can_swing:
		return {action = &"attack", weapon = melee, target = t}
	return {action = &"wait"}


## Roda n encontros iguais com recursos novos a cada vez.
## loadout: {loaded, reserve, bandage, medkit, gun ("pistol"), melee ("knife")}.
func batch(n: int, enemy_ids: Array, loadout: Dictionary, opts := {}) -> Dictionary:
	var agg := _agg()
	for i in n:
		var p := new_player(int(loadout.get("loaded", 0)), int(loadout.get("reserve", 0)),
				int(loadout.get("bandage", 0)), int(loadout.get("medkit", 0)), -1,
				String(loadout.get("gun", "pistol")), String(loadout.get("melee", "knife")))
		_add(agg, run_encounter(p, enemy_ids, opts))
	return _finish(agg, n)


## Ato I inteiro em sequência: vida, balas e curas passam de um encontro ao outro. Entre encontros
## cura fora da luta (grátis) se vida < heal_between; recarrega o tambor fora da luta.
## plan: Array de {enemies, opts?, pistol?, gain?}. Encontros antes de "pistol": true são só com a
## arma branca (pé de cabra se supply.weapons tem "crowbar"; senão faca). gain (T-115): itens
## achados antes do encontro ({ammo, bandage, medkit}; balas vão para a reserva). enemies vazio:
## só coleta (sem luta).
func run_act(plan: Array, supply: Dictionary, heal_between := 65, extra := {}) -> Dictionary:
	var melee := "crowbar" if (supply.get("weapons", {}) as Dictionary).has("crowbar") else "knife"
	var p := new_player(0, 0, int(supply.get("bandage", 0)), int(supply.get("medkit", 0)), -1,
			"pistol", melee)
	var ammo := int(supply.get("ammo", 0))
	var res := {result = &"win", hp_lost = 0, shots = 0, heals = 0, rounds = 0, dry_at = -1, encounters = 0,
		swings = 0}
	for i in plan.size():
		var step: Dictionary = plan[i]
		if bool(step.get("pistol", false)) and ammo > 0:
			var cap := int(data["weapons"]["pistol"]["capacity"])
			p.mag = mini(cap, ammo)
			p.reserve = ammo - p.mag
			ammo = 0
		var gain: Dictionary = step.get("gain", {})
		p.reserve += int(gain.get("ammo", 0))
		p.bandage += int(gain.get("bandage", 0))
		p.medkit += int(gain.get("medkit", 0))
		res.encounters = i + 1
		if (step["enemies"] as Array).is_empty():
			continue
		# Fora da luta: recarrega e cura.
		var fill := mini(int(data["weapons"]["pistol"]["capacity"]) - p.mag, p.reserve)
		p.mag += fill
		p.reserve -= fill
		while p.hp < heal_between and (p.bandage > 0 or p.medkit > 0):
			var item := &"bandage" if p.bandage > 0 else &"medkit"
			p[item] -= 1
			p.hp = CombatRules.heal(p.hp, p.max_hp, CombatRules.heal_amount(data["items"], item))
			res.heals += 1
		var o: Dictionary = step.get("opts", {}).duplicate()
		o.merge(extra)
		var r := run_encounter(p, step["enemies"], o)
		res.hp_lost += r.hp_lost
		res.shots += r.shots
		res.heals += r.heals
		res.rounds += r.rounds
		res.swings += r.swings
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


## Números do inimigo; com "base" (ex.: ferido), o base sobrescrito pelo próprio (como Infected).
func _stats(id: String) -> Dictionary:
	var all: Dictionary = data["enemies"]
	var own: Dictionary = all[id]
	if not own.has("base"):
		return own
	var out: Dictionary = (all.get(String(own["base"]), {}) as Dictionary).duplicate(true)
	out.merge(own, true)
	out.erase("base")
	return out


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
		rounds_max = 0, shots_max = 0, swings = 0, counters = 0}


func _add(agg: Dictionary, r: Dictionary) -> void:
	agg[String(r.result)] += 1
	agg.hp_lost += r.hp_lost
	agg.shots += r.shots
	agg.heals += r.heals
	agg.rounds += r.rounds
	agg.swings += r.swings
	agg.counters += r.counters
	agg.rounds_max = maxi(agg.rounds_max, r.rounds)
	agg.shots_max = maxi(agg.shots_max, r.shots)


func _finish(agg: Dictionary, n: int) -> Dictionary:
	var f := float(maxi(n, 1))
	return {n = n, win_pct = 100.0 * agg.win / f, dead_pct = 100.0 * agg.dead / f,
		timeout_pct = 100.0 * agg.timeout / f, hp_lost = agg.hp_lost / f, shots = agg.shots / f,
		heals = agg.heals / f, rounds = agg.rounds / f, rounds_max = agg.rounds_max, shots_max = agg.shots_max,
		swings = agg.swings / f, counters = agg.counters / f}
