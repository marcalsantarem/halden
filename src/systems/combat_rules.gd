class_name CombatRules
## Regras do combate por turnos (docs/design/combate-turnos.md).
## Lógica pura: só funções static, sem nós nem cena. Números de conteúdo em data/combate_ato1.json.

# Faixas de distância (seção 2).
const BAND_NEAR := 0
const BAND_MID := 1
const BAND_FAR := 2
const NEAR_PX := 40.0
const MID_PX := 110.0
const FAR_PX := 200.0
## Onde o atacante para ao chegar no jogador (dentro de Perto).
const CONTACT_PX := 24.0

# Chance de acerto (seção 3).
const BASE_CHANCE: Array[int] = [85, 65, 40]  # Perto, Médio, Longe
const AIM_BONUS := 20
const AIM_LEVEL_BONUS := 5
const AIM_LEVEL_MAX := 3
const DARK_PENALTY := 25
const SHAKY_PENALTY := 15
const SHAKY_BELOW_HP := 35
const CHANCE_MIN := 5
const CHANCE_MAX := 95

# Cores da mira (decisão 13): firme >= 75, incerto 50–74, difícil < 50.
const TIER_FIRM_MIN := 75
const TIER_UNCERTAIN_MIN := 50

# Outras regras.
const GRAB_PENALTY := 10  # dano automático se, agarrado, escolher outra ação
const QUIET_LOSE_MID := 50  # % de perder o rastro a Médio
const QUIET_LOSE_FAR := 80  # % a Longe
const AGITATION_MAX := 3


## Faixa da distância: 0 Perto, 1 Médio, 2 Longe, −1 fora da luta (> 200 px).
static func band(dist_px: float) -> int:
	if dist_px <= NEAR_PX:
		return BAND_NEAR
	if dist_px <= MID_PX:
		return BAND_MID
	if dist_px <= FAR_PX:
		return BAND_FAR
	return -1


## Tipo de início do encontro (seção 1).
## surprise: alvo não alerta; ambush: jogador no escuro, correndo ou inimigo fora da visão; contact: o resto.
static func encounter_start(player_lit: bool, player_running: bool, enemy_unseen: bool, enemy_alert: bool) -> StringName:
	if not enemy_alert:
		return &"surprise"
	if not player_lit or player_running or enemy_unseen:
		return &"ambush"
	return &"contact"


## Mãos tremendo: vida abaixo de 35.
static func shaky(hp: int) -> bool:
	return hp < SHAKY_BELOW_HP


## Chance de acerto em %, limitada a 5–95. Fora de alcance (faixa −1) dá 0.
static func hit_chance(band: int, aimed: bool, aim_level: int, target_dark: bool, shaky: bool) -> int:
	if band < BAND_NEAR or band > BAND_FAR:
		return 0
	var c := BASE_CHANCE[band]
	if aimed:
		c += AIM_BONUS
	c += AIM_LEVEL_BONUS * clampi(aim_level, 0, AIM_LEVEL_MAX)
	if target_dark:
		c -= DARK_PENALTY
	if shaky:
		c -= SHAKY_PENALTY
	return clampi(c, CHANCE_MIN, CHANCE_MAX)


## Cor da mira para a chance: firm, uncertain ou hard.
static func hit_tier(chance: int) -> StringName:
	if chance >= TIER_FIRM_MIN:
		return &"firm"
	if chance >= TIER_UNCERTAIN_MIN:
		return &"uncertain"
	return &"hard"


## Sorteia o acerto: d100 <= chance.
static func roll_hit(chance: int, rng: RandomNumberGenerator) -> bool:
	return rng.randi_range(1, 100) <= chance


## Dano fixo da arma; a Perto multiplica por near_multiplier (pistola: 10 → 15).
## Fora do alcance da arma (range_px; arma branca só Perto): 0.
static func damage(weapon: Dictionary, band: int) -> int:
	if not in_reach(weapon, band):
		return 0
	var base := float(weapon.get("damage", 0))
	if band == BAND_NEAR:
		base *= float(weapon.get("near_multiplier", 1.0))
	return roundi(base)


## Dano do golpe de surpresa (encontro "surprise": o 1º golpe em alvo não alerta). Arma branca com
## surprise_multiplier (faca de cozinha, T-132: ×2 = 30, derruba o comum) multiplica o dano;
## as outras armas dão o dano normal.
static func surprise_damage(weapon: Dictionary, band_value: int) -> int:
	var base := damage(weapon, band_value)
	if not is_melee(weapon):
		return base
	return roundi(base * float(weapon.get("surprise_multiplier", 1.0)))


## Arma branca (sem munição): tem "melee": true no JSON.
static func is_melee(weapon: Dictionary) -> bool:
	return bool(weapon.get("melee", false))


## Faixa máxima que a arma alcança (range_px): faca e pé de cabra só Perto; pistola até Longe.
static func reach_band(weapon: Dictionary) -> int:
	return band(float(weapon.get("range_px", FAR_PX)))


## A arma alcança um alvo nessa faixa.
static func in_reach(weapon: Dictionary, band_value: int) -> bool:
	return band_value >= BAND_NEAR and band_value <= reach_band(weapon)


## Golpe de arma branca que empurra (knockback_px > 0, ex.: pé de cabra) solta o agarrão de
## quem levou o golpe (decisão 29: o pé de cabra abre distância).
static func releases_grab(weapon: Dictionary) -> bool:
	return is_melee(weapon) and float(weapon.get("knockback_px", 0)) > 0.0


## Chance (%) de o infectado golpeado contra-atacar na hora (counter_pct; faca, decisão 29).
static func counter_chance(weapon: Dictionary) -> int:
	return clampi(int(weapon.get("counter_pct", 0)), 0, 100)


## Sorteia o contra-ataque ao golpe de arma branca: só se o alvo sobreviveu e não está atordoado.
## Contra-ataque = o dano normal do infectado, e quem agarra agarra (o jogador se expôs).
## Golpe de surpresa (alvo não alerta; faca, T-132) não dá contra-ataque.
static func roll_counter(weapon: Dictionary, target_alive: bool, target_stunned: int,
		rng: RandomNumberGenerator, surprise := false) -> bool:
	var c := counter_chance(weapon)
	if c <= 0 or not target_alive or target_stunned > 0 or surprise:
		return false
	return rng.randi_range(1, 100) <= c


## Vida depois de curar: soma e não passa do máximo (decisão 21).
static func heal(hp: int, max_hp: int, amount: int) -> int:
	return clampi(hp + maxi(0, amount), 0, max_hp)


## Quanto o item cura (items[id].heal em data/combate_ato1.json); 0 se não for cura.
static func heal_amount(items: Dictionary, item: StringName) -> int:
	return int(items.get(String(item), {}).get("heal", 0))


## Próxima ação do inimigo. Retorna {action, move_px, target, damage}.
## - action: advance, attack, grab, hesitate, scream, leap_back, sit, idle.
## - move_px: quanto anda nesta rodada (para o alvo; em leap_back, para longe do jogador).
## - target: &"player" ou &"noise" (comum indo ao barulho mais alto).
## - damage: dano de attack/grab (0 nas outras).
## Chaves de ctx (todas opcionais):
## - round: int, rodada do encontro (1 = primeira). Padrão 1.
## - ambush: bool, rodada de emboscada (quem chega a Perto já ataca/agarra).
## - stunned: int, rodadas de atordoamento restantes (> 0: idle).
## - agitation: int 0–3 (em incubação). Padrão: agitation_start do inimigo.
## - louder_noise_dist: float, distância ao barulho mais alto que o jogador (< 0: nenhum). Comum.
## - last_action: StringName, ação da rodada anterior (corredor).
## - awake: bool, agachado já acordado.
## - shot_near: bool, tiro a até 110 px do agachado nesta rodada.
## - lit: bool, lanterna apontada no agachado.
## - first_attack_done: bool, agachado já deu o 1º bote.
static func enemy_intent(enemy: Dictionary, dist_px: float, ctx: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	if int(ctx.get("stunned", 0)) > 0:
		return _intent(&"idle")
	match String(enemy.get("pattern", "")):
		"common":
			return _intent_common(enemy, dist_px, ctx)
		"incubating":
			return _intent_incubating(enemy, dist_px, ctx)
		"crouched":
			return _intent_crouched(enemy, dist_px, ctx)
		"runner":
			return _intent_runner(enemy, dist_px, ctx)
		"collapsed":
			return _intent_collapsed(enemy, dist_px, ctx, rng)
	return _intent(&"idle")


## Ficar quieto: perde o rastro com 50% a Médio, 80% a Longe. A Perto nunca; fora da luta sempre.
static func quiet_lose_track(band: int, rng: RandomNumberGenerator) -> bool:
	match band:
		BAND_NEAR:
			return false
		BAND_MID:
			return rng.randi_range(1, 100) <= QUIET_LOSE_MID
		BAND_FAR:
			return rng.randi_range(1, 100) <= QUIET_LOSE_FAR
	return true


## Fugir: só exige ninguém a Perto (decisão 39).
static func can_flee(near_count: int) -> bool:
	return near_count == 0


## Nova agitação do estágio 1 após uma ação do jogador (0–3; 0 = acalmado e fica).
## talk −1; aim (mirar nele), flashlight (lanterna na cara), noise (barulho perto), shoot +1.
static func calm_step(agitation: int, action: StringName) -> int:
	if agitation <= 0:
		return 0
	match action:
		&"talk":
			agitation -= 1
		&"aim", &"flashlight", &"noise", &"shoot":
			agitation += 1
	return clampi(agitation, 0, AGITATION_MAX)


# --- Padrões (seção 5) ---

static func _intent(action: StringName, move_px := 0.0, damage_amount := 0, target: StringName = &"player") -> Dictionary:
	return {action = action, move_px = move_px, target = target, damage = damage_amount}


static func _attack(enemy: Dictionary, move_px := 0.0, damage_amount := -1) -> Dictionary:
	var dmg := int(enemy.get("damage", 0)) if damage_amount < 0 else damage_amount
	var action: StringName = &"grab" if bool(enemy.get("grabs", false)) else &"attack"
	return _intent(action, move_px, dmg)


## Aproxima-se do jogador: a Perto ataca; senão anda até o passo (parando em CONTACT_PX).
## Na emboscada, quem chega a Perto já ataca/agarra.
static func _approach(enemy: Dictionary, dist_px: float, ctx: Dictionary, step_px: float, damage_amount := -1) -> Dictionary:
	if dist_px <= NEAR_PX:
		return _attack(enemy, 0.0, damage_amount)
	var move := minf(step_px, maxf(0.0, dist_px - CONTACT_PX))
	if bool(ctx.get("ambush", false)) and dist_px - move <= NEAR_PX:
		return _attack(enemy, move, damage_amount)
	return _intent(&"advance", move)


static func _intent_common(enemy: Dictionary, dist_px: float, ctx: Dictionary) -> Dictionary:
	var step := float(enemy.get("step_px", 0))
	var noise := float(ctx.get("louder_noise_dist", -1.0))
	# A Perto ele agarra; fora disso vira para o barulho mais alto.
	if dist_px > NEAR_PX and noise >= 0.0:
		return _intent(&"advance", minf(step, noise), 0, &"noise")
	return _approach(enemy, dist_px, ctx, step)


static func _intent_incubating(enemy: Dictionary, dist_px: float, ctx: Dictionary) -> Dictionary:
	var agitation := int(ctx.get("agitation", enemy.get("agitation_start", 2)))
	if agitation <= 0:
		return _intent(&"sit")
	var step := float(enemy.get("step_px", 0))
	if agitation >= AGITATION_MAX:
		return _approach(enemy, dist_px, ctx, step)
	# Agitação 1–2: rodada ímpar treme/fala, par avança/ataca.
	if int(ctx.get("round", 1)) % 2 == 1:
		return _intent(&"hesitate")
	return _approach(enemy, dist_px, ctx, step)


static func _intent_crouched(enemy: Dictionary, dist_px: float, ctx: Dictionary) -> Dictionary:
	var first_dmg := int(enemy.get("first_damage", enemy.get("damage", 0)))
	var dmg := int(enemy.get("damage", 0)) if bool(ctx.get("first_attack_done", false)) else first_dmg
	var step := float(enemy.get("step_px", 0))
	if bool(ctx.get("awake", false)):
		return _approach(enemy, dist_px, ctx, step, dmg)
	var wakes := bool(ctx.get("shot_near", false)) or bool(ctx.get("lit", false)) or dist_px <= NEAR_PX
	if not wakes:
		return _intent(&"idle")  # continua comendo, fora da luta
	# Acorda e dá o bote na mesma rodada se estiver a Perto ou Médio.
	if dist_px <= MID_PX:
		return _attack(enemy, maxf(0.0, dist_px - CONTACT_PX), dmg)
	return _intent(&"advance", minf(step, dist_px - CONTACT_PX))


static func _intent_runner(enemy: Dictionary, dist_px: float, ctx: Dictionary) -> Dictionary:
	if int(ctx.get("round", 1)) <= 1:
		return _intent(&"scream")
	if StringName(ctx.get("last_action", &"")) == &"attack":
		return _intent(&"leap_back", float(enemy.get("leap_back_px", 60)))
	return _approach(enemy, dist_px, ctx, float(enemy.get("step_px", 0)))


static func _intent_collapsed(enemy: Dictionary, dist_px: float, ctx: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var options: Array = enemy.get("step_options", [0])
	var step := float(options[rng.randi_range(0, options.size() - 1)])
	if step <= 0.0:
		return _intent(&"hesitate")  # espasmo: parado (janela)
	if dist_px <= NEAR_PX:
		return _attack(enemy)
	# Sorteio do passo máximo: salta e ataca a Médio.
	if band(dist_px) == BAND_MID and step >= float(options.max()):
		return _attack(enemy, maxf(0.0, dist_px - CONTACT_PX))
	return _approach(enemy, dist_px, ctx, step)
