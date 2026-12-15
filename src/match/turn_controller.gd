class_name TurnController
extends Node
## Encontro por turnos no próprio cenário (combate-turnos.md 1, 2, 4, 5; decisões 12–14).
## Guarda participantes, rodada e vez; aplica as ações do jogador e as intenções dos
## infectados no mundo usando CombatRules. A UI (T-005) usa available_actions, available_items,
## do_action, intent_for, hit_tier_for e os sinais.
## Intenção: planejada uma vez no começo da vez do jogador (um sorteio por infectado por rodada);
## a mesma serve para mostrar (intent_for) e para agir. Só muda se a ação do jogador mudar a
## situação do infectado (distância, atordoado, agitação); aí é refeita com o mesmo sorteio.
##
## world: objeto com has_los(a, b), is_lit(pos), player_lit(), emit_noise(origin, radius, source),
## move_actor(actor, to) -> Vector2 (ponto alcançável), infected_list() e set_frozen(bool).
## Opcional: nav_route(from, to) -> PackedVector2Array (caminho em volta das paredes; vazio se
## a linha é livre) — com ele, avançar segue o caminho (T-025).
##
## Modo (combate-simplificado.md 8, decisão 25): &"simple" (padrão) ou &"classic"; só troca fora
## da luta (set_mode). No simples: ações shoot/push/item/flee (reload no lugar de shoot com tambor
## vazio), sem Mirar; infectados agem um de cada vez (ENEMY_STEP_S cada); lanterna acesa aponta
## sozinha para o alvo do tiro; "falar" automático no fim da rodada (incubação não atacada nem
## iluminada: agitação −1). Nos dois modos: actor_started(actor) a cada vez (jogador ou infectado),
## turn_order() e action_resolved(info) sempre com target, hit, damage e text_key.
##
## Arma em mãos (T-023, decisões 23 e 25): shoot é "Atacar" com player.equipped. Arma de fogo:
## como sempre. Arma branca (faca, pé de cabra): só alvo a Perto, sem munição;
## info.weapon e info.melee. Troca com player.equip(id), livre (não gasta a vez).
##
## Animações (T-056): cada ação toca a animação do ator (play_action: shoot, melee, reload, push,
## use; infectado attack, hit, stun) e info.anim_s guarda a duração. Com animate, a vez seguinte
## espera a animação curta (até PLAYER_ANIM_MAX_S / ENEMY_ANIM_MAX_S), sem travar o turno.
##
## Fuga e atordoamento (T-091, QA J3): Fugir vale sem ninguém a Perto que não esteja atordoado,
## ou logo depois de um Recuar que saiu do lugar (recuar e fugir) ou de um Empurrão que atordoou
## (empurrar e fugir, mesmo contra a parede); nunca agarrado. Empurrão não atordoa quem estava atordoado na rodada anterior (info.resisted): contra
## a parede a luta não trava em empurrões sem fim.
##
## Golpe de surpresa (T-137, decisões 74; faca.md): no encontro "surprise" do clássico, a 1ª ação
## do jogador, se for golpe de arma branca com surprise_multiplier (faca) no alvo que abriu o
## encontro a Perto, usa CombatRules.surprise_damage (×2) e, acertando, não tem contra-ataque
## (info.surprise). Errou: segue normal (contra-ataque de 25%). Não vale no simplificado.

signal encounter_started(kind: StringName)
signal turn_changed(whose: StringName)
signal action_resolved(info: Dictionary)
signal encounter_ended(result: StringName)
## Começa a vez de um ator: o jogador ou um infectado (no simples, um de cada vez).
signal actor_started(actor: Node)

const MODE_CLASSIC := &"classic"
const MODE_SIMPLE := &"simple"
const MODES: Array[StringName] = [&"classic", &"simple"]
## Ações do modo simples (reload só aparece no lugar de shoot, com tambor vazio).
const SIMPLE_ACTIONS: Array[StringName] = [&"shoot", &"reload", &"push", &"item", &"flee"]

const ACTIONS: Array[StringName] = [&"shoot", &"aim", &"reload", &"push", &"retreat",
	&"item", &"flashlight", &"quiet", &"talk", &"flee"]
## Itens de cura, na ordem do padrão (curativo antes de kit).
const ITEMS: Array[StringName] = [&"bandage", &"medkit"]
const ENEMY_PHASE_S := 0.6  # clássico: infectados agem juntos em até 0,6 s
const ENEMY_STEP_S := 0.35  # simples: cada infectado age em ~0,35 s
const MOVE_ANIM_S := 0.22
const PLAYER_ANIM_MAX_S := 0.5  # a fase dos infectados espera a ação do jogador até isso
const ENEMY_ANIM_MAX_S := 0.8  # cada infectado (ou a fase toda, no clássico) espera até isso
const RETREAT_MIN_PX := 12.0  # Recuar que anda menos que isso (parede atrás) não abre a fuga

var world: Object
var player: Node2D
var data: Dictionary = {}
var rng := RandomNumberGenerator.new()
var animate := true  # falso nos testes: tudo síncrono
## &"simple" ou &"classic" (troque com set_mode, fora da luta).
var mode: StringName = MODE_CLASSIC

var active := false
var kind: StringName = &""
var round_num := 0
var whose: StringName = &"none"  # &"player", &"enemies" ou &"none"
var participants: Array[Node2D] = []
var last_noise := Vector2.ZERO
var _last_noise_by_player := false
var _phase_id := 0
var _plans := {}  # infectado -> {intent, seed, dist, ctx}
var _order: Array = []  # ordem da rodada (jogador e infectados)
var _hostile := {}  # simples: infectados atacados/iluminados pelo jogador nesta rodada
var _disengaged := false  # última ação: Recuar que saiu do lugar ou Empurrão que atordoou (dá para fugir)
## T-137: alvo do golpe de surpresa (o que abriu o encontro "surprise", clássico); some na 1ª ação.
var surprise_target: Node2D = null


func _init() -> void:
	rng.randomize()


func setup(p_world: Object, p_player: Node2D, p_data: Dictionary) -> void:
	world = p_world
	player = p_player
	data = p_data


## Troca o modo (&"classic" / &"simple"). Só fora da luta; retorna se trocou.
func set_mode(m: StringName) -> bool:
	if active or not MODES.has(m):
		return false
	mode = m
	return true


func is_simple() -> bool:
	return mode == MODE_SIMPLE


## Começa o encontro com os infectados dados (kind: contact, ambush ou surprise).
func start(p_kind: StringName, enemies: Array) -> void:
	if active:
		return
	active = true
	kind = p_kind
	round_num = 1
	participants.clear()
	_hostile.clear()
	_disengaged = false
	for e in enemies:
		_join(e)
	surprise_target = null
	if kind == &"surprise" and not is_simple():
		player.aimed = true  # 1º tiro já conta como Mirar
		if not enemies.is_empty() and enemies[0] is Node2D:
			surprise_target = enemies[0]  # T-137: golpe de surpresa da faca
	player.in_turn = true
	player.running = false
	if world:
		world.set_frozen(true)
	encounter_started.emit(kind)
	if kind == &"ambush":
		_enemy_phase(true)
	else:
		_set_turn(&"player")


func is_participant(e: Node) -> bool:
	return participants.has(e)


## Ações possíveis agora (vazio fora da vez do jogador). Talk só com estágio 1 por perto.
func available_actions() -> Array[StringName]:
	var out: Array[StringName] = []
	if not active or whose != &"player":
		return out
	if is_simple():
		for a in SIMPLE_ACTIONS:
			if unavailable_reason(a) == &"":
				out.append(a)
		return out
	var near := _near_count()
	if unavailable_reason(&"shoot") == &"":
		out.append(&"shoot")
	if unavailable_reason(&"aim") == &"":
		out.append(&"aim")
	if unavailable_reason(&"reload") == &"":
		out.append(&"reload")
	if near > 0:
		out.append(&"push")
	out.append(&"retreat")
	if not _usable_items().is_empty():
		out.append(&"item")
	out.append(&"flashlight")
	if near == 0 and not _player_lit():
		out.append(&"quiet")
	for e in participants:
		if _calmable(e) and not e.shot_by_player:
			out.append(&"talk")
			break
	if unavailable_reason(&"flee") == &"":
		out.append(&"flee")
	return out


## Por que a ação não dá agora (&"" = dá). target (opcional): alvo de shoot/push.
## Motivos: wait (fora da vez), not_in_mode, no_target, far, empty (tambor vazio: recarregue),
## full_mag, no_ammo, no_weapon (sem arma em mãos / sem a pistola), nobody_near, someone_near, no_item, full_hp, aimed, lit, no_listener,
## grabbed (fugir agarrado).
func unavailable_reason(action: StringName, target: Node = null) -> StringName:
	if not active or whose != &"player":
		return &"wait"
	if not ACTIONS.has(action) or (is_simple() and not SIMPLE_ACTIONS.has(action)):
		return &"not_in_mode"
	var near := _near_count()
	match action:
		&"shoot":
			if not has_weapon():
				return &"no_weapon"
			if participants.is_empty():
				return &"no_target"
			var w := weapon()
			if CombatRules.is_melee(w):
				if near == 0:
					return &"nobody_near"
				if target is Node2D and participants.has(target) and not CombatRules.in_reach(w, CombatRules.band(_dist(target))):
					return &"far"
			else:
				if target is Node2D and CombatRules.band(_dist(target)) < 0:
					return &"far"
				if is_simple() and player.mag <= 0 and player.reserve > 0:
					return &"empty"
		&"aim":
			if not has_weapon():
				return &"no_weapon"
			if player.aimed:
				return &"aimed"
		&"reload":
			if not player.weapons.has(&"pistol"):
				return &"no_weapon"
			if player.reserve <= 0:
				return &"no_ammo"
			if is_simple() and player.mag > 0:
				return &"full_mag"
			if player.mag >= player.mag_capacity:
				return &"full_mag"
		&"push":
			if near == 0:
				return &"nobody_near"
			if target is Node2D and participants.has(target) and CombatRules.band(_dist(target)) != CombatRules.BAND_NEAR:
				return &"far"
		&"item":
			if player.bandages <= 0 and player.medkits <= 0:
				return &"no_item"
			if player.hp >= player.max_hp:
				return &"full_hp"
		&"quiet":
			if near > 0:
				return &"someone_near"
			if _player_lit():
				return &"lit"
		&"talk":
			var ok := false
			for e in participants:
				if _calmable(e) and not e.shot_by_player:
					ok = true
			if not ok:
				return &"no_listener"
		&"flee":
			if is_instance_valid(player.grabbed_by):
				return &"grabbed"
			if not _disengaged and not CombatRules.can_flee(_near_count(true)):
				return &"someone_near"
	return &""


## Ordem da rodada: jogador e infectados (emboscada: infectados antes; depois, do mais perto ao
## mais longe). Só quem ainda está na luta; reforço entra no fim. Vazio fora da luta.
func turn_order() -> Array:
	var out: Array = []
	if not active:
		return out
	for a in _order:
		if a == player or (is_instance_valid(a) and participants.has(a)):
			out.append(a)
	for e in participants:
		if is_instance_valid(e) and not out.has(e):
			out.append(e)
	if not out.has(player):
		out.push_front(player)
	return out


## Itens que dá para usar agora (&"bandage", &"medkit"), na ordem do padrão. Vazio fora da vez.
func available_items() -> Array[StringName]:
	if not active or whose != &"player":
		return [] as Array[StringName]
	return _usable_items()


## Próxima ação planejada do infectado nesta rodada ({action, move_px, target, damage});
## vazio se ele não está na luta. É a mesma que ele fará se o jogador não mudar a situação dele.
func intent_for(e: Node) -> Dictionary:
	if not active or not participants.has(e) or not _plans.has(e):
		return {}
	return (_plans[e].intent as Dictionary).duplicate()


## Faz a ação do jogador. target: infectado (atirar, empurrar, lanterna); point: destino de recuar;
## item: &"bandage" ou &"medkit" (vazio = padrão, curativo antes de kit).
## Retorna o info também emitido em action_resolved.
func do_action(action: StringName, target: Node = null, point := Vector2.ZERO, item: StringName = &"") -> Dictionary:
	# Atirar com o tambor vazio e bala na reserva recarrega (T-034); clique seco só sem nada.
	var auto_reload: bool = action == &"shoot" and active and whose == &"player" \
		and has_weapon() and not CombatRules.is_melee(weapon()) and player.mag <= 0 and player.reserve > 0
	if auto_reload:
		action = &"reload"
	var info := {actor = &"player", action = action, ok = false, target = null, hit = false, damage = 0,
		text_key = &"turn.unavailable"}
	if auto_reload:
		info.auto_reload = true
	if not available_actions().has(action):
		info.reason = &"unavailable"
		info.why = unavailable_reason(action, target)
		return info
	if action == &"item" and item != &"" and not available_items().has(item):
		info.reason = &"unavailable"
		info.why = &"no_item"
		info.item = item
		return info
	info.ok = true
	var first_target := surprise_target  # T-137: só a 1ª ação do encontro
	surprise_target = null
	var grabber: Node2D = player.grabbed_by if is_instance_valid(player.grabbed_by) else null
	match action:
		&"shoot":
			if CombatRules.is_melee(weapon()):
				_do_melee(_pick_near(target), info, first_target)
			else:
				_do_shoot(_pick_target(target), info)
		&"aim":
			player.aimed = true
		&"reload":
			var rev := _pistol()
			var n := mini(int(rev.get("reload_per_round", 3)), mini(player.mag_capacity - player.mag, player.reserve))
			player.mag += n
			player.reserve -= n
			info.loaded = n
		&"push":
			_do_push(_pick_near(target), info)
		&"retreat":
			_do_retreat(point, grabber, info)
		&"item":
			_do_item(item if item != &"" else available_items()[0], info)
		&"flashlight":
			if target is Node2D:
				player.aim_at((target as Node2D).global_position)
				player.set_flashlight(true)
				info.target = target
			else:
				player.toggle_flashlight()
			info.on = player.flashlight_on
		&"quiet":
			_do_quiet(info)
		&"talk":
			_do_talk(target, info)
		&"flee":
			_noise(player.global_position, 85.0, player)
			# Fuga dá carência real: quem estava na luta perde o rastro por um tempo (QA A2).
			var grace := float(_encounter().get("flee_grace_s", 3))
			for e in participants:
				if is_instance_valid(e):
					e.lose_track(e.global_position, grace)
	# Agarrado: qualquer escolha que não seja empurrar ou atirar nele custa +10.
	if grabber and action != &"push" and not (action == &"shoot" and info.get("target") == grabber):
		_hurt_player(CombatRules.GRAB_PENALTY)
		info.grab_penalty = CombatRules.GRAB_PENALTY
	if action in [&"shoot", &"push"] and info.target is Node2D:
		_hostile[info.target] = true
	if action == &"retreat":
		_disengaged = not info.get("blocked", false) and (info.to as Vector2).distance_to(info.from) >= RETREAT_MIN_PX
	else:
		_disengaged = action == &"push" and info.target is Node2D and not info.get("resisted", false) \
			and int(info.target.stunned) > 0
	info.anim_s = _animate_player(info)
	info.text_key = _text_key(info)
	action_resolved.emit(info)
	if action == &"flee":
		_end(&"fled")
		return info
	if player.hp <= 0:
		_end(&"dead")
		return info
	_drop_far()
	if participants.is_empty():
		_end(&"cleared" if info.get("downed", false) else &"lost")
		return info
	_enemy_phase(false, minf(float(info.anim_s), PLAYER_ANIM_MAX_S))
	return info


## Cor da mira para o alvo: firm, uncertain ou hard (decisão 13).
func hit_tier_for(target: Node) -> StringName:
	return CombatRules.hit_tier(hit_chance_for(target))


func hit_chance_for(target: Node) -> int:
	if not (target is Node2D) or not is_instance_valid(target):
		return 0
	var t := target as Node2D
	var b := CombatRules.band(player.global_position.distance_to(t.global_position))
	var dark: bool = world != null and not world.is_lit(t.global_position)
	return CombatRules.hit_chance(b, player.aimed and not is_simple(), player.aim_level, dark, CombatRules.shaky(player.hp))


## Termina à força (ex.: reinício da sala).
func abort() -> void:
	if active:
		_end(&"aborted")


# --- Ações do jogador ---

func _do_shoot(target: Node2D, info: Dictionary) -> void:
	var rev := _pistol()
	info.target = target
	info.weapon = &"pistol"
	if player.mag <= 0:
		info.dry = true  # clique seco: gasta a rodada
		return
	player.mag -= int(rev.get("ammo_cost", 1))
	if is_simple() and player.flashlight_on:
		# Lanterna automática: acesa, aponta sozinha para o alvo (ilumina e irrita).
		player.aim_at(target.global_position)
		info.lit = true
	var chance := hit_chance_for(target)
	var b := CombatRules.band(player.global_position.distance_to(target.global_position))
	info.chance = chance
	info.tier = CombatRules.hit_tier(chance)
	info.band = b
	info.hit = CombatRules.roll_hit(chance, rng)
	player.aimed = false
	target.shot_by_player = true
	_noise(player.global_position, float(rev.get("noise_px", 200)), player)
	if not info.hit:
		return
	var dmg := CombatRules.damage(rev, b)
	info.damage = dmg
	target.hp -= dmg
	if target.hp <= 0:
		_knock_down(target)
		info.downed = true
		return
	_actor_anim(target, &"hit")
	if bool(target.stats.get("shot_knockback", true)):
		_shove(target, player.global_position, float(rev.get("knockback_px", 16)))


## Arma branca a Perto: mesma chance de acerto do tiro, sem munição; barulho da arma.
## surprise_on: alvo do golpe de surpresa (T-137); golpe nele com a faca a Perto vale ×2.
func _do_melee(target: Node2D, info: Dictionary, surprise_on: Node2D = null) -> void:
	var w := weapon()
	info.target = target
	info.weapon = player.equipped
	info.melee = true
	var chance := hit_chance_for(target)
	var b := CombatRules.band(_dist(target))
	info.chance = chance
	info.tier = CombatRules.hit_tier(chance)
	info.band = b
	info.hit = CombatRules.roll_hit(chance, rng)
	player.aimed = false
	target.shot_by_player = true  # atacado: não dá mais para falar com ele
	_noise(player.global_position, float(w.get("noise_px", 0)), player)
	var surprise := is_surprise_strike(target, w, b, surprise_on)
	if info.hit:
		info.surprise = surprise
		_melee_hit(target, w, b, info, CombatRules.surprise_damage(w, b) if surprise else -1)
	_melee_counter(target, w, info)


## T-137: o golpe é de surpresa? Alvo do encontro "surprise" (clássico), arma com
## surprise_multiplier > 1 (faca) e a Perto.
func is_surprise_strike(target: Node, w: Dictionary, b: int, surprise_on: Node) -> bool:
	return surprise_on != null and target == surprise_on and not is_simple() and b == CombatRules.BAND_NEAR \
		and CombatRules.is_melee(w) and float(w.get("surprise_multiplier", 1.0)) > 1.0


func _melee_hit(target: Node2D, w: Dictionary, b: int, info: Dictionary, dmg := -1) -> void:
	if dmg < 0:
		dmg = CombatRules.damage(w, b)
	info.damage = dmg
	target.hp -= dmg
	if target.hp <= 0:
		_knock_down(target)
		info.downed = true
		return
	_actor_anim(target, &"hit")
	if float(w.get("knockback_px", 0)) > 0.0 and bool(target.stats.get("shot_knockback", true)):
		_shove(target, player.global_position, float(w.get("knockback_px", 0)))
	# Pé de cabra (decisão 29): o golpe que empurra solta o agarrão.
	if player.grabbed_by == target and CombatRules.releases_grab(w):
		player.grabbed_by = null
		info.released = true


## Faca (decisão 29): golpear expõe. O golpeado que sobrevive (e não está atordoado) pode
## contra-atacar na hora, acertando ou não o golpe: leva o dano dele e, se agarra, agarra.
func _melee_counter(target: Node2D, w: Dictionary, info: Dictionary) -> void:
	if info.get("downed", false) or not is_instance_valid(target):
		return
	if not CombatRules.roll_counter(w, target.hp > 0, int(target.stunned), rng, bool(info.get("surprise", false))):
		return
	var dmg := int(target.stats.get("damage", 0))
	_hurt_player(dmg)
	info.counter = dmg
	if bool(target.stats.get("grabs", false)) and player.hp > 0:
		player.grabbed_by = target


func _do_push(target: Node2D, info: Dictionary) -> void:
	var push := _push()
	info.target = target
	_shove(target, player.global_position, float(push.get("push_px", 56)))
	var stun := int(target.stats.get("push_stun", 1))
	# Atordoado na rodada anterior: não atordoa de novo (QA J3, empurrões sem fim na parede).
	if stun > 0 and int(target.get_meta(&"stun_round", -100)) >= round_num - 1:
		info.resisted = true
	elif stun > 0:
		target.stunned = maxi(int(target.stunned), stun)
		target.set_meta(&"stun_round", round_num)
		_actor_anim(target, &"stun")
	if player.grabbed_by == target:
		player.grabbed_by = null
	_noise(player.global_position, float(push.get("noise_px", 40)), player)


func _do_retreat(point: Vector2, grabber: Node2D, info: Dictionary) -> void:
	if grabber:
		info.blocked = true  # agarrado não sai do lugar
		return
	var max_px := float(data.get("player", {}).get("retreat_px", 48))
	var v := point - player.global_position
	var dest := player.global_position + v.limit_length(max_px)
	if world:
		dest = world.move_actor(player, dest)
	info.from = player.global_position
	info.to = dest
	_move(player, dest)


## Cura (decisão 21): gasta 1 do item e a vez; não passa do máximo. info.heal = quanto subiu.
func _do_item(item: StringName, info: Dictionary) -> void:
	info.item = item
	info.heal = player.consume_heal(item)


func _do_quiet(info: Dictionary) -> void:
	var lost: Array = []
	for e in participants.duplicate():
		var b := CombatRules.band(player.global_position.distance_to(e.global_position))
		if CombatRules.quiet_lose_track(b, rng):
			lost.append(e)
			_leave(e)
			# Vai ao último barulho; se foi do próprio jogador, fica onde está.
			e.lose_track(e.global_position if _last_noise_by_player else last_noise)
	info.lost = lost


func _do_talk(target: Node, info: Dictionary) -> void:
	for e in participants:
		if (target == null or e == target) and _calmable(e):
			e.set_meta(&"agitation", CombatRules.calm_step(int(e.get_meta(&"agitation", 2)), &"talk"))
			info.target = e
			break
	_noise(player.global_position, 30.0, player)


# --- Fase dos infectados ---

## lead_s: espera antes (animação da ação do jogador, com animate).
func _enemy_phase(ambush: bool, lead_s := 0.0) -> void:
	var order := _by_distance()
	_order = order + [player] if ambush else [player] + order
	_set_turn(&"enemies")
	_phase_id += 1
	var id := _phase_id
	if lead_s > 0.0 and animate and is_inside_tree():
		await get_tree().create_timer(lead_s).timeout
		if id != _phase_id or not active:
			return
	var seq := is_simple()
	var moves: Array = []  # [nó, de, para] ou [nó, de, para, pontos do caminho]
	var anim_s := 0.0  # animação mais longa da fase (clássico)
	for e in order:
		if not is_instance_valid(e) or not participants.has(e):
			continue
		actor_started.emit(e)
		var intent := _intent_now(e, ambush)
		e.turn_round += 1
		if e.stunned > 0:
			e.stunned -= 1
		var a := minf(_apply_intent(e, intent, moves), ENEMY_ANIM_MAX_S)
		anim_s = maxf(anim_s, a)
		e.last_action = intent.action
		if seq:
			# Simples: um de cada vez (~0,35 s, ou a animação curta dele), para a ordem ficar legível.
			_animate_moves(moves, ENEMY_STEP_S)
			moves.clear()
			if animate and is_inside_tree() and player.hp > 0:
				await get_tree().create_timer(maxf(ENEMY_STEP_S, a)).timeout
				if id != _phase_id or not active:
					return
		if player.hp <= 0:
			break
	_plans.clear()
	_advance_reinforcements(moves)
	_animate_moves(moves, ENEMY_STEP_S if seq else ENEMY_PHASE_S)
	var wait := ENEMY_STEP_S if seq else maxf(ENEMY_PHASE_S, anim_s)
	if player.hp <= 0:
		_finish_phase(&"dead", wait)
		return
	if seq and not ambush:
		_auto_talk()
	_hostile.clear()
	if not ambush:
		round_num += 1
	_drop_far()
	if participants.is_empty():
		_finish_phase(&"lost", wait)
		return
	_finish_phase(&"", wait)


## Simples: "falar" automático no fim da rodada. Incubação que o jogador não atacou nem iluminou
## nesta rodada (e nunca levou tiro dele) perde 1 de agitação.
func _auto_talk() -> void:
	for e in participants:
		if not is_instance_valid(e) or _hostile.has(e) or e.shot_by_player:
			continue
		if _calmable(e):
			e.set_meta(&"agitation", CombatRules.calm_step(int(e.get_meta(&"agitation", 2)), &"talk"))


## Retorna a duração (s) da animação que o infectado tocou (0: nenhuma).
func _apply_intent(e: Node2D, intent: Dictionary, moves: Array) -> float:
	var action: StringName = intent.action
	var move_px := float(intent.get("move_px", 0.0))
	var to_player := (player.global_position - e.global_position)
	match action:
		&"advance", &"attack", &"grab":
			if move_px > 0.0:
				var route := _route(e, player.global_position)
				if route.is_empty():
					_queue_move(e, _free_spot(e, e.global_position + to_player.limit_length(move_px), move_px), moves)
				else:
					_queue_path(e, route, move_px, CombatRules.CONTACT_PX, moves)
			if action != &"advance":
				_hurt_player(int(intent.get("damage", 0)))
				if action == &"grab" and player.hp > 0:
					player.grabbed_by = e
		&"leap_back":
			_queue_move(e, e.global_position - to_player.normalized() * move_px, moves)
		&"scream":
			e.screamed = true
			_noise(e.global_position, float(e.stats.get("scream_px", 200)), e)
		&"sit":
			_leave(e)
	e.facing = to_player.normalized() if to_player.length() > 0.5 else e.facing
	var hits := action in [&"attack", &"grab"]
	var anim_s := _actor_anim(e, &"attack") if hits else 0.0  # grab: bote, depois segura (grab)
	action_resolved.emit({actor = e, action = action, target = player if hits else null, hit = hits,
		damage = int(intent.get("damage", 0)) if hits else 0, text_key = StringName("enemy.%s" % action),
		anim_s = anim_s})
	return anim_s


## Alertas fora da luta andam no ritmo deles até o barulho; entram ao cruzar 200 px.
func _advance_reinforcements(moves: Array) -> void:
	if world == null:
		return
	for e in world.infected_list():
		if participants.has(e) or not is_instance_valid(e) or e.hp <= 0 or not e.is_alert() or e.lost_track:
			continue
		var goal: Vector2 = player.global_position if e.is_chasing() else e.target_point
		var step := float(e.stats.get("step_px", 40))
		var v: Vector2 = goal - e.global_position
		if v.length() > 2.0:
			var route := _route(e, goal)
			if route.is_empty():
				_queue_move(e, e.global_position + v.limit_length(step), moves)
			else:
				_queue_path(e, route, step, CombatRules.CONTACT_PX if e.is_chasing() else 0.0, moves)
		if Perception.joins_encounter(true, _dist(e)):
			_join(e)


func _finish_phase(end_result: StringName, wait := ENEMY_PHASE_S) -> void:
	_phase_id += 1
	var id := _phase_id
	if animate and is_inside_tree():
		await get_tree().create_timer(wait).timeout
		if id != _phase_id or not active:
			return
	if end_result != &"":
		_end(end_result)
	else:
		_set_turn(&"player")


# --- Intenção (uma por rodada) ---

func _intent_ctx(e: Node2D, ambush: bool) -> Dictionary:
	return {
		round = e.turn_round + 1, ambush = ambush, stunned = e.stunned,
		last_action = e.last_action, agitation = int(e.get_meta(&"agitation", 2)),
	}


## Planeja a intenção de cada participante para a rodada (um sorteio por infectado).
func _plan_intents() -> void:
	_plans.clear()
	for e in participants:
		if is_instance_valid(e):
			_plans[e] = _make_plan(e, false, rng.randi())


func _make_plan(e: Node2D, ambush: bool, seed_value: int) -> Dictionary:
	var ctx := _intent_ctx(e, ambush)
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	var d := _walk_dist(e)
	return {intent = CombatRules.enemy_intent(e.stats, d, ctx, r), seed = seed_value, dist = d, ctx = ctx}


## Intenção que o infectado executa agora: a planejada, ou refeita (mesmo sorteio) se a
## ação do jogador mudou a situação dele.
func _intent_now(e: Node2D, ambush: bool) -> Dictionary:
	var plan: Dictionary = _plans.get(e, {})
	if plan.is_empty():
		return _make_plan(e, ambush, rng.randi()).intent
	if is_equal_approx(plan.dist, _walk_dist(e)) and plan.ctx == _intent_ctx(e, ambush):
		return plan.intent
	return _make_plan(e, ambush, plan.seed).intent


# --- Utilidades ---

func _join(e: Node2D) -> void:
	if participants.has(e):
		return
	participants.append(e)
	e.in_encounter = true
	e.in_turn = true
	e.turn_round = 1 if e.screamed else 0  # corredor que já gritou não grita de novo
	e.stunned = 0
	e.remove_meta(&"stun_round")
	e.last_action = &""
	e.chase(player.global_position)


func _leave(e: Node2D) -> void:
	participants.erase(e)
	if is_instance_valid(e):
		e.in_encounter = false


## Sai da luta quem passou de 200 px (continua perseguindo em tempo real).
func _drop_far() -> void:
	for e in participants.duplicate():
		if not is_instance_valid(e) or e.hp <= 0:
			participants.erase(e)
		elif CombatRules.band(_dist(e)) < 0:
			_leave(e)


func _knock_down(e: Node2D) -> void:
	_leave(e)
	if player.grabbed_by == e:
		player.grabbed_by = null
	e.knock_down()


func _end(result: StringName) -> void:
	if not active:
		return
	active = false
	surprise_target = null
	_phase_id += 1
	for e in participants:
		if is_instance_valid(e):
			e.in_encounter = false
	participants.clear()
	_plans.clear()
	_order.clear()
	_hostile.clear()
	player.in_turn = false
	player.grabbed_by = null
	player.aimed = false
	if world:
		world.set_frozen(false)
	_set_turn(&"none")
	encounter_ended.emit(result)


func _set_turn(w: StringName) -> void:
	whose = w
	if w == &"player":
		_order = [player] + _by_distance()
		_plan_intents()
	turn_changed.emit(w)
	if w == &"player":
		actor_started.emit(player)


func _hurt_player(amount: int) -> void:
	if amount <= 0:
		return
	player.hp = maxi(0, player.hp - amount)
	player.aimed = false  # Mirar se perde ao levar dano
	if player.hp > 0:
		_actor_anim(player, &"hit")  # a zero, a queda (death) é do próprio jogador


## Animação de uma vez da ação do jogador (info já resolvido). Retorna a duração (s).
func _animate_player(info: Dictionary) -> float:
	var anim: StringName = &""
	match info.action:
		&"shoot":
			if info.get("melee", false):
				anim = &"melee"
			elif not info.get("dry", false):
				anim = &"shoot"
		&"reload":
			anim = &"reload"
		&"push":
			anim = &"push"
		&"item":
			anim = &"use"
	# Agarrado que levou a multa já tocou hit; a ação dele vem por cima.
	return _actor_anim(player, anim) if anim != &"" else 0.0


## Toca a animação no ator (play_action), se ele tiver; retorna a duração (s).
func _actor_anim(actor: Object, anim: StringName) -> float:
	if actor == null or not is_instance_valid(actor) or not actor.has_method(&"play_action"):
		return 0.0
	return float(actor.play_action(anim))


func _noise(origin: Vector2, radius: float, source: Node) -> void:
	last_noise = origin
	_last_noise_by_player = source == player
	if world and radius > 0.0:
		world.emit_noise(origin, radius, source)


## Empurra o alvo para longe de from (tiro ou empurrão), respeitando paredes.
func _shove(target: Node2D, from: Vector2, px: float) -> void:
	var dir := (target.global_position - from).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var dest := target.global_position + dir * px
	if world:
		dest = world.move_actor(target, dest)
	_move(target, dest)


## Vaga para o infectado perto do destino: longe spacing_px dos outros e alcançável (sem
## parede no meio). Se o destino está ocupado ou bloqueado, procura outra vaga em volta do
## jogador (girando para os dois lados e, se preciso, um pouco mais longe), a até max_px dele;
## fica com a mais perto do jogador (QA A3). Sem vaga, fica onde está.
func _free_spot(e: Node2D, desired: Vector2, max_px: float) -> Vector2:
	var from := e.global_position
	var center := player.global_position
	var gap := spacing_px()
	if _spot_ok(e, desired, gap):
		return desired
	var r0 := maxf(CombatRules.CONTACT_PX, center.distance_to(desired))
	var step := 2.0 * asin(minf(1.0, gap / (2.0 * r0)))
	var tries := int(ceil(PI / step))
	var base := (desired - center).angle()
	var best := from
	var best_score := INF
	var r := r0
	while r <= center.distance_to(from) + 0.5:
		for k in range(-tries, tries + 1):
			var cand := center + Vector2.from_angle(base + k * step) * r
			cand = from + (cand - from).limit_length(max_px)
			var score := cand.distance_to(center) + absf(k) * 0.5
			if score < best_score and _spot_ok(e, cand, gap):
				best = cand
				best_score = score
		r += gap * 0.5
	return best


## Ponto livre (spacing_px dos outros), fora do jogador e sem parede no caminho.
func _spot_ok(e: Node2D, p: Vector2, gap: float) -> bool:
	if p.distance_to(player.global_position) < CombatRules.CONTACT_PX - 1.0:
		return false
	if world and world.move_actor(e, p).distance_to(p) > 1.0:
		return false
	return _spot_free(e, p, gap)


func _spot_free(e: Node2D, p: Vector2, gap: float) -> bool:
	var others: Array = world.infected_list() if world else participants
	for o in others:
		if o != e and is_instance_valid(o) and o.hp > 0 and o.global_position.distance_to(p) < gap:
			return false
	return true


## Espaço mínimo entre infectados (data: encounter.spacing_px).
func spacing_px() -> float:
	return float(_encounter().get("spacing_px", 20))


## Distância a pé até o jogador (pelo caminho em volta das paredes): a intenção usa esta,
## para não atacar através da parede nem andar menos que o preciso.
func _walk_dist(e: Node2D) -> float:
	var route := _route(e, player.global_position)
	return _dist(e) if route.is_empty() else NavGrid.length(e.global_position, route)


## Caminho que contorna paredes até goal (T-025). Vazio: linha reta livre ou mundo sem
## navegação (world.nav_route).
func _route(e: Node2D, goal: Vector2) -> PackedVector2Array:
	if world == null or not world.has_method(&"nav_route"):
		return PackedVector2Array()
	return world.nav_route(e.global_position, goal)


## Anda até max_px pelo caminho, parando a stop_px do fim. Se o ponto de parada está ocupado
## (spacing_px de outro) ou perto demais do jogador, recua pelo caminho até achar vaga; sem
## vaga, fica onde está. O movimento guarda os pontos do caminho para a animação.
func _queue_path(e: Node2D, route: PackedVector2Array, max_px: float, stop_px: float, moves: Array) -> void:
	var from := e.global_position
	var travel := minf(max_px, NavGrid.length(from, route) - stop_px)
	var gap := spacing_px()
	while travel > 0.5:
		var pts := NavGrid.walk(from, route, travel)
		var to: Vector2 = pts[pts.size() - 1]
		if to.distance_to(player.global_position) >= CombatRules.CONTACT_PX - 1.0 and _spot_free(e, to, gap):
			moves.append([e, from, to, pts])
			e.global_position = to
			return
		travel -= gap * 0.5


func _queue_move(node: Node2D, to: Vector2, moves: Array) -> void:
	if world:
		to = world.move_actor(node, to)
	moves.append([node, node.global_position, to])
	node.global_position = to


func _move(node: Node2D, to: Vector2) -> void:
	_animate_moves([[node, node.global_position, to]])
	node.global_position = to


func _animate_moves(moves: Array, span := ENEMY_PHASE_S) -> void:
	if not animate or not is_inside_tree() or moves.is_empty():
		return
	var gap := maxf(0.0, span - MOVE_ANIM_S) / maxf(1.0, moves.size())
	for i in moves.size():
		var m: Array = moves[i]
		var node: Node2D = m[0]
		if not is_instance_valid(node):
			continue
		node.global_position = m[1]
		var tw := node.create_tween()
		tw.tween_interval(gap * i)
		if m.size() > 3:  # pelo caminho em volta da parede: um trecho por ponto
			var pts: PackedVector2Array = m[3]
			var total := maxf(0.001, NavGrid.length(m[1], pts))
			var prev: Vector2 = m[1]
			for p in pts:
				var t := MOVE_ANIM_S * prev.distance_to(p) / total
				if t > 0.0:
					tw.tween_property(node, ^"global_position", p, t)
				prev = p
			continue
		tw.tween_property(node, ^"global_position", m[2], MOVE_ANIM_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _pick_target(target: Node) -> Node2D:
	if target is Node2D and participants.has(target):
		return target
	return _nearest()


func _pick_near(target: Node) -> Node2D:
	if target is Node2D and participants.has(target) and CombatRules.band(_dist(target)) == CombatRules.BAND_NEAR:
		return target
	if is_instance_valid(player.grabbed_by) and participants.has(player.grabbed_by):
		return player.grabbed_by
	return _nearest()


func _by_distance() -> Array:
	var out := participants.filter(func(e): return is_instance_valid(e))
	out.sort_custom(func(a, b): return _dist(a) < _dist(b))
	return out


## Chave de texto (data/i18n) do resultado da ação do jogador.
func _text_key(info: Dictionary) -> StringName:
	match info.action:
		&"shoot":
			if info.get("dry", false):
				return &"msg.dry"
			if info.get("downed", false):
				return &"msg.downed"
			return &"msg.hit" if info.hit else &"msg.miss"
		&"aim":
			return &"msg.aim"
		&"reload":
			return &"msg.reload"
		&"push":
			return &"msg.push"
		&"retreat":
			return &"msg.retreat_blocked" if info.get("blocked", false) else &"msg.retreat"
		&"item":
			return &"msg.item_medkit" if info.get("item") == &"medkit" else &"msg.item_bandage"
		&"flashlight":
			return &"msg.light_on" if info.get("on", false) else &"msg.light_off"
		&"quiet":
			return &"msg.quiet" if not (info.get("lost", []) as Array).is_empty() else &"msg.quiet_none"
		&"talk":
			return &"msg.talk"
		&"flee":
			return &"msg.flee"
	return &""


## Estágio 1 que dá para acalmar (falar); o ferido do posto não dá (decisão 50: "calmable": false).
func _calmable(e: Node) -> bool:
	return int(e.stats.get("stage", 2)) == 1 and bool(e.stats.get("calmable", true))


func _nearest() -> Node2D:
	var best: Node2D = null
	for e in participants:
		if best == null or _dist(e) < _dist(best):
			best = e
	return best


## Quantos estão a Perto (awake_only: sem contar os atordoados, que não seguram a fuga).
func _near_count(awake_only := false) -> int:
	var n := 0
	for e in participants:
		if awake_only and int(e.stunned) > 0:
			continue
		if CombatRules.band(_dist(e)) == CombatRules.BAND_NEAR:
			n += 1
	return n


func _dist(e: Node2D) -> float:
	return player.global_position.distance_to(e.global_position)


func _usable_items() -> Array[StringName]:
	return player.usable_heals()


func _player_lit() -> bool:
	return world.player_lit() if world else player.flashlight_on


## Números da arma em mãos (CombatData.weapons[player.equipped]); vazio sem arma em mãos;
## pistola se o id não estiver nos dados.
func weapon() -> Dictionary:
	if not has_weapon():
		return {}
	var all: Dictionary = data.get("weapons", {})
	var id := String(player.equipped)
	return all.get(id, {}) if all.has(id) and id != "push" else _pistol()


## Tem arma em mãos? Sem arma (decisão 28, começo do Ato I): Atacar indisponível (no_weapon).
func has_weapon() -> bool:
	return player != null and player.equipped != &""


func _pistol() -> Dictionary:
	return data.get("weapons", {}).get("pistol", {})


func _encounter() -> Dictionary:
	return data.get("encounter", {})


func _push() -> Dictionary:
	return data.get("weapons", {}).get("push", {})
