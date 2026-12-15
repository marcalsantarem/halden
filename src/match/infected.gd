class_name Infected
extends CharacterBody2D
## Infectado na exploração (GDD 4.3, 4.4, 5): comum vaga, ouve, persegue e desiste;
## corredor fica parado até ouvir/perceber, grita e corre. Gemido periódico revela a
## silhueta no escuro. Longe do jogador entra em modo econômico (GDD 10.4).
## No modo turno (in_turn) para; o TurnController move e aplica dano.
## Animações (T-056): base idle/walk (grab enquanto agarra o jogador); ações de uma vez (alert,
## attack, hit, stun) por play_action; derrubado toca death, some aos poucos e sai da árvore.
## T-085 (decisão 50): "ferido" (homem ferido, estágio 1, folha própria) começa sentado (SEATED,
## idle sentado), não ouve nem persegue; fala (TALK, "fala") e levanta (RISE, "levantar") pelo
## CampaignEnemies; acordado (awake) age como o comum. Sentado é "interactable" (USAR fala).
## T-100 (furtividade): no mapa da campanha (sight_cone) vê em cone pela direção do olhar (look),
## com alcance menor no escuro e com o jogador agachado, cortado por paredes e prédios. Calmo, ao
## ver ou ouvir fica alerta e vai investigar; só investigando, vendo o jogador por
## Perception.CONFIRM_S, passa a perseguir (e daí o modo turno). Aviso discreto: anel no
## infectado (âmbar: ouviu/desconfiou; vermelho: viu e persegue) e o sinal alerted.

signal downed(infected: Infected)
## Ficou alerta: reason &"heard" (barulho), &"seen" (desconfiou: vai investigar) ou &"chase" (viu).
signal alerted(infected: Infected, reason: StringName)

enum State { WANDER, IDLE, INVESTIGATE, CHASE, SCREAM, SEATED, TALK, RISE }

@export var kind: StringName = &"common"  # &"common", &"runner" ou &"ferido"
@export var wander_radius := 56.0

const RADIUS := 5.0
const ECONOMY_PX := 420.0  # além disso: sem perseguição nem visão
const ECONOMY_EVERY := 6  # quadros de física por atualização no modo econômico
const LOSE_AFTER_S := 4.0  # sem ver o jogador por isso: desiste
const INVESTIGATE_WAIT_S := 3.0
const SCREAM_S := 0.7
## T-110: alcance do som do gemido (px do mundo).
const MOAN_AUDIBLE_PX := 220.0
const MOAN_MIN_S := 4.0
const MOAN_MAX_S := 9.0
const MOAN_SHOW_S := 1.3
const MOAN_RING_PX := 44.0
## Velocidades em px/s: [vagar, ir ao barulho, perseguir].
## Velocidade (px/s) em que walk_* toca no ritmo exportado; acima/abaixo, proporcional.
const WALK_ANIM_SPEED := 40.0
## Corredor: o mesmo sprite do comum com outra modulação (até ter folha própria).
const RUNNER_MODULATE := Color(1.0, 0.74, 0.68)
## Cores dos olhos na paleta do infectado (infectado_comum.lua: E e F).
const EYE_COLORS := ["a3201a", "ef4a3a"]
const PATH_REFRESH_S := 1.0  # refaz o caminho no máximo assim (custo baixo)
const PATH_GOAL_MOVE_PX := 12.0  # ou quando o destino anda isso
const DEATH_FADE_S := 0.5  # depois do último quadro de death, some (decisão 14)
## Jogador caído (QA H1): quem está a menos disso se afasta, de lado na tela se estiver na
## frente do corpo, para a queda (death) aparecer.
const DEAD_GAP_PX := 44.0
const STAND_OFF_SPEED := 36.0
## Aviso de alerta (T-100): anel curto no infectado.
const ALERT_RING_PX := 22.0
const ALERT_SUSPECT_COLOR := Color(1.0, 0.78, 0.3, 0.85)
const ALERT_CHASE_COLOR := Color(1.0, 0.3, 0.22, 0.95)
const SPEEDS := {&"common": [14.0, 32.0, 44.0], &"runner": [0.0, 96.0, 104.0]}
## T-137 (roteiro 2.4, decisão 72): de dia (room.slow_by_day) o comum anda a 75%
## (vagar 10,5, investigar 24, perseguir 33 px/s) e vê menos (Perception.DAY_SIGHT_SCALE).
const DAY_SPEED_SCALE := 0.75
const WOUNDED := &"ferido"
## Estados do ferido antes de acordar (parado, sem percepção).
const CALM_STATES := [State.SEATED, State.TALK, State.RISE]

var state := State.WANDER
var stats: Dictionary = {}  # inimigo do CombatData (padrão, vida, passo, dano)
var hp := 30
var max_hp := 30
var room: Node = null

# Modo turno.
var in_turn := false
var in_encounter := false
var stunned := 0
var turn_round := 0  # rodadas deste infectado no encontro atual
var last_action: StringName = &""
var screamed := false
var shot_by_player := false
var lost_track := false  # perdeu o rastro (Ficar quieto): não volta à luta só pela distância
var spacing_px := 20.0  # distância mínima de outro infectado ao perseguir (data: encounter)
var _blind_t := 0.0  # depois da fuga do jogador: não o percebe por este tempo

var target_point := Vector2.ZERO
var home := Vector2.ZERO
var economy := false
var facing := Vector2.DOWN

var _rng := RandomNumberGenerator.new()
var _timer := 0.0  # uso conforme o estado
var _lose_t := 0.0
var _moan_t := 0.0
var _moan_show := 0.0
var _frame := 0
var _eco_acc := 0.0
var _reveal: Node2D
var sprite: AnimatedSprite2D
var _last_pos := Vector2.ZERO
var _tween_speed := 0.0
var _tween_hold := 0.0
var _tween_step := Vector2.ZERO
# Navegação (T-025): caminho em volta das paredes até o destino atual.
var _path := PackedVector2Array()
var _path_goal := Vector2.INF
var _path_age := 0.0
## Direção em 8 sentidos (IsoMath.dir8: 0 = e ... 2 = s ... 6 = n) que a IsoActorView escolhe.
var dir8 := 2
## Folha do sprite (a silhueta do gemido usa a mesma).
var sheet := SpriteSheet.INFECTED
## Para onde o corpo olha no mundo (jogador ao perseguir/no turno, senão o movimento).
var look := Vector2.DOWN
## Ação de uma vez tocando agora (base da tag, ex.: "attack"); vazio = animação base.
var action_anim := ""
var dying := false  # derrubado, tocando death antes de sumir
## Ferido: false = ainda sentado/conversando (não levantou).
var awake := true
## T-099: estado de repouso (mapa da campanha: "vagando" = WANDER, "parado" = IDLE); -1 = o do tipo
## (corredor parado, os outros vagando). Vale ao restaurar e ao desistir da perseguição.
var rest_state := -1
## T-100: visão em cone (infectados do mapa da campanha); falso: percepção da sala de teste.
var sight_cone := false
var _suspect_t := 0.0  # investigando: tempo vendo o jogador (CONFIRM_S: persegue)


func _ready() -> void:
	add_to_group(&"infected")
	add_to_group(NoiseEmitter.LISTENERS)
	if is_wounded():
		sheet = SpriteSheet.WOUNDED
		awake = false
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	sprite = SpriteSheet.make_sprite(sheet)
	if kind == &"runner":
		sprite.self_modulate = RUNNER_MODULATE
	sprite.frame = _rng.randi() % maxi(1, sprite.sprite_frames.get_frame_count(sprite.animation))
	add_child(sprite)
	_last_pos = position
	_reveal = _Reveal.new()
	_reveal.owner_infected = self
	add_child(_reveal)
	_rng.randomize()
	home = global_position if is_inside_tree() else position
	target_point = home
	reset_state()
	_moan_t = _rng.randf_range(1.0, MOAN_MAX_S)
	if stats.is_empty():
		setup({})


## Números do combate para este tipo (CombatData.enemies[kind]; use stats_for).
func setup(enemy: Dictionary) -> void:
	if not enemy.is_empty():
		stats = enemy
	elif stats.is_empty():
		stats = {"pattern": String(kind), "hp": 30, "step_px": 40, "damage": 15}
	max_hp = int(stats.get("hp", 30))
	hp = max_hp
	if stats.has("agitation_start"):
		set_meta(&"agitation", int(stats["agitation_start"]))


## Números do tipo em enemies (CombatData): o item do kind; com "base", o item base
## completado pelos campos dele (ex.: ferido = incubating sem acalmar).
static func stats_for(enemies: Dictionary, p_kind: StringName) -> Dictionary:
	var own: Dictionary = enemies.get(String(p_kind), {})
	if not own.has("base"):
		return own
	var out: Dictionary = (enemies.get(String(own["base"]), {}) as Dictionary).duplicate(true)
	out.merge(own, true)
	out.erase("base")
	return out


func is_wounded() -> bool:
	return kind == WOUNDED


## Ferido ainda sentado ou conversando (não levantou nem foi atacado).
func is_calm_wounded() -> bool:
	return is_wounded() and not awake and hp > 0 and not dying


## Estado de repouso do tipo: corredor parado, ferido sentado (se não acordou), o resto vaga.
func reset_state() -> void:
	action_anim = ""
	if is_wounded() and not awake:
		state = State.SEATED
		if not is_in_group(&"interactable"):
			add_to_group(&"interactable")
	else:
		state = idle_state()
		if is_in_group(&"interactable"):
			remove_from_group(&"interactable")


## Ferido: começa a falar (olha para o jogador; anima "fala").
func start_talk() -> void:
	if is_calm_wounded():
		state = State.TALK
		Audio.play("ferido_fala", MatchAudio.pos_of(self))  # T-110


## Ferido: levanta (anima "levantar") e acorda. Retorna a duração (s).
func rise() -> float:
	if not is_calm_wounded():
		return 0.0
	state = State.RISE
	awake = true
	if is_in_group(&"interactable"):
		remove_from_group(&"interactable")
	return play_action(&"levantar")


## Acorda o ferido sem a conversa (foi puxado para a luta, ou já fugiram dele).
func wake() -> void:
	if not is_wounded() or awake:
		return
	awake = true
	reset_state()


## USAR no ferido sentado: o CampaignEnemies começa a conversa.
func can_interact() -> bool:
	return is_calm_wounded() and state == State.SEATED


func interact(_p: Node) -> void:
	var f: Variant = room.get(&"foes") if room else null
	if f != null and can_interact():
		f.start_talk(self)


func is_alert() -> bool:
	return state == State.INVESTIGATE or state == State.CHASE or state == State.SCREAM


func is_chasing() -> bool:
	return state == State.CHASE


## Ouve um barulho (NoiseEmitter): fica alerta e vai até a origem.
func hear(origin: Vector2, radius: float, source: Node) -> void:
	if hp <= 0 or not awake or not Perception.hears(global_position.distance_to(origin), radius):
		return
	if state == State.CHASE:
		if source != null and source.is_in_group(&"player"):
			target_point = origin
		return
	var was_calm := not is_alert()
	target_point = origin
	lost_track = false
	if kind == &"runner" and not screamed and not in_turn:
		_start_scream()
	elif state != State.SCREAM:
		state = State.INVESTIGATE
		_timer = 0.0
		_suspect_t = 0.0
	if was_calm and not in_turn:
		notify_alert(&"heard")


## Começa a perseguir o jogador (viu ou foi puxado para a luta).
func chase(point: Vector2) -> void:
	wake()
	target_point = point
	lost_track = false
	_lose_t = 0.0
	state = State.CHASE


## Perde o rastro (Ficar quieto, fuga) e vai ao último barulho. blind_s: tempo sem perceber
## o jogador (fuga).
func lose_track(point: Vector2, blind_s := 0.0) -> void:
	target_point = point
	lost_track = true
	state = State.INVESTIGATE
	_timer = 0.0
	_lose_t = 0.0
	_blind_t = maxf(_blind_t, blind_s)


func is_blind() -> bool:
	return _blind_t > 0.0


## Derrubado: sai da luta e do mundo na hora; na árvore toca death, fica no último quadro,
## esmaece e some (decisão 14). animate falso (ex.: carregar checkpoint): some já.
func knock_down(animate := true) -> void:
	if dying:
		return
	hp = 0
	in_encounter = false
	remove_from_group(&"infected")
	remove_from_group(NoiseEmitter.LISTENERS)
	downed.emit(self)
	dying = true
	if _reveal:
		_reveal.visible = false
	if not animate or not is_inside_tree() or not SpriteSheet.has_anim(sprite, "death"):
		queue_free()
		return
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	action_anim = ""
	sprite.speed_scale = 1.0
	SpriteSheet.play_anim(sprite, "death", dir8, true)
	var tw := create_tween()
	tw.tween_interval(SpriteSheet.length_s(sprite, "death"))
	tw.tween_property(self, ^"modulate:a", 0.0, DEATH_FADE_S)
	tw.tween_callback(queue_free)


## Toca uma ação de uma vez (alert, attack, hit, stun) na direção atual; ao terminar, volta à
## base. Retorna a duração (s); 0 se não tocou (derrubado ou sem a animação).
func play_action(anim: StringName) -> float:
	if sprite == null or dying or hp <= 0 or not SpriteSheet.has_anim(sprite, anim):
		return 0.0
	action_anim = String(anim)
	sprite.speed_scale = 1.0
	SpriteSheet.play_anim(sprite, action_anim, dir8, true)
	return SpriteSheet.length_s(sprite, action_anim)


## Segurando o jogador (agarrão do modo turno).
func is_grabbing() -> bool:
	var p: Variant = room.get(&"player") if room else null
	return p is Node2D and is_instance_valid(p) and p.get(&"grabbed_by") == self


func _physics_process(delta: float) -> void:
	if dying:
		return
	_moan_tick(delta)
	if not in_turn:
		_blind_t = maxf(0.0, _blind_t - delta)
	if in_turn or hp <= 0 or state in CALM_STATES:
		velocity = Vector2.ZERO
		return
	var player: Node2D = room.player if room else null
	if player != null and player.hp <= 0:
		_stand_off(player)
		return
	economy = player != null and global_position.distance_to(player.global_position) > ECONOMY_PX
	if economy:
		_frame += 1
		_eco_acc += delta
		if _frame % ECONOMY_EVERY != 0:
			return
		delta = _eco_acc
		_eco_acc = 0.0
	else:
		_eco_acc = 0.0
		if player:
			_perceive(player, delta)
	_act(delta)


func _process(delta: float) -> void:
	if dying:
		return
	# Velocidade da física; no modo turno, o deslocamento da animação do TurnController.
	var step := position - _last_pos
	_last_pos = position
	if step.length() > 0.01 and delta > 0.0:
		_tween_speed = step.length() / delta
		_tween_step = step
		_tween_hold = 0.12
	else:
		_tween_hold = maxf(0.0, _tween_hold - delta)
	var speed := 0.0 if in_turn else velocity.length()
	var move := Vector2.ZERO if in_turn else velocity
	if speed <= 0.0 and _tween_hold > 0.0:
		speed = _tween_speed
		move = _tween_step
	var player: Node2D = room.player if room else null
	update_facing(move, player.global_position if player else null)
	update_animation(speed)
	if _reveal.visible:
		_reveal.queue_redraw()


## Perseguindo ou em turno olha para o protagonista (player_pos); senão para onde anda.
## Parado, mantém a última direção.
func update_facing(move: Vector2, player_pos: Variant = null) -> void:
	var v := move
	if player_pos is Vector2 and (in_turn or state == State.CHASE or state == State.TALK or state == State.RISE):
		v = player_pos - global_position
	if v.length_squared() >= 0.0001:
		look = v


## Ação de uma vez até o fim (segue a direção); depois a base: grab agarrando, walk andando
## (no ritmo da velocidade), senão idle.
func update_animation(speed: float) -> void:
	if sprite == null or dying:
		return
	if action_anim != "":
		if SpriteSheet.base_of(sprite.animation) == action_anim and sprite.is_playing():
			SpriteSheet.play_anim(sprite, action_anim, dir8)
			return
		action_anim = ""
	var walking := speed > 2.0
	if is_grabbing() and SpriteSheet.has_anim(sprite, "grab"):
		SpriteSheet.play_anim(sprite, "grab", dir8)
		sprite.speed_scale = 1.0
		return
	if is_wounded() and not walking:
		_wounded_pose()
		return
	SpriteSheet.apply(sprite, walking, dir8)
	sprite.speed_scale = clampf(speed / WALK_ANIM_SPEED, 0.35, 2.6) if walking else 1.0


## Ferido parado: sentado (idle), falando (fala); em pé, `idle_em_pe` (T-089; sem ela, o 1º quadro do walk
## — o idle da folha é sentado).
func _wounded_pose() -> void:
	sprite.speed_scale = 1.0
	if state == State.SEATED or (state == State.RISE and not awake):
		SpriteSheet.play_anim(sprite, "idle", dir8)
	elif state == State.TALK and SpriteSheet.has_anim(sprite, "fala"):
		SpriteSheet.play_anim(sprite, "fala", dir8)
	elif not awake:
		SpriteSheet.play_anim(sprite, "idle", dir8)
	elif SpriteSheet.has_anim(sprite, "idle_em_pe"):
		SpriteSheet.play_anim(sprite, "idle_em_pe", dir8)
	else:
		SpriteSheet.play_anim(sprite, "walk", dir8)
		sprite.pause()
		sprite.frame = 0


func _perceive(player: Node2D, delta: float) -> void:
	if player.hp <= 0 or _blind_t > 0.0:
		return
	var dist := global_position.distance_to(player.global_position)
	if dist > Perception.FLASHLIGHT_RANGE_PX + 20.0:
		if state == State.CHASE:
			_lose_t += delta
		return
	var los: bool = room.has_los(global_position, player.global_position)
	if state == State.CHASE:
		if Perception.keeps_track(dist, los, room.player_lit()):
			target_point = player.global_position
			_lose_t = 0.0
		else:
			_lose_t += delta
		return
	if state == State.SCREAM:
		return
	if sight_cone:
		_perceive_sight(player, dist, los, delta)
		return
	var lit: bool = player.flashlight_lights(global_position)
	if Perception.notices(dist, player.flashlight_on, lit, los, room.night):
		target_point = player.global_position
		play_action(&"alert")
		if kind == &"runner" and not screamed:
			_start_scream()
		else:
			chase(player.global_position)


## T-100: visão em cone. Calmo e vendo: alerta, vai ao ponto onde viu (investigar). Investigando
## e vendo por CONFIRM_S (ou colado nele): persegue. Corredor: grita ao ver, como antes.
func _perceive_sight(player: Node2D, dist: float, los: bool, delta: float) -> void:
	var crouch := bool(player.get(&"crouching"))
	var dark: bool = room.night and not room.player_lit()
	if not Perception.sees(global_position, look, player.global_position, los, dark, crouch, slowed_by_day()):
		return
	target_point = player.global_position
	if kind == &"runner" and not screamed:
		play_action(&"alert")
		_start_scream()
		notify_alert(&"chase")
		return
	if state == State.INVESTIGATE:
		_suspect_t += delta
		if _suspect_t >= Perception.CONFIRM_S or dist <= Perception.close_radius(crouch):
			chase(player.global_position)
			notify_alert(&"chase")
		return
	play_action(&"alert")
	state = State.INVESTIGATE
	_timer = 0.0
	_suspect_t = 0.0
	lost_track = false
	notify_alert(&"seen")


## Aviso de que viu/ouviu: anel curto no infectado (âmbar ou vermelho) e o sinal alerted.
func notify_alert(reason: StringName) -> void:
	if is_inside_tree():
		NoiseEmitter.spawn_ring(self, global_position, ALERT_RING_PX,
			ALERT_CHASE_COLOR if reason == &"chase" else ALERT_SUSPECT_COLOR)
	alerted.emit(self, reason)


## T-137: comum num mapa de dia (a sala diz: room.slow_by_day()).
func slowed_by_day() -> bool:
	return kind == &"common" and room != null and room.has_method(&"slow_by_day") and room.slow_by_day()


## Velocidades [vagar, investigar, perseguir] agora (de dia, o comum mais lento).
func speeds() -> Array:
	var sp: Array = SPEEDS.get(kind, SPEEDS[&"common"])
	if slowed_by_day():
		return sp.map(func(v): return v * DAY_SPEED_SCALE)
	return sp


func _act(delta: float) -> void:
	var sp := speeds()
	match state:
		State.IDLE:
			velocity = Vector2.ZERO
		State.WANDER:
			_timer -= delta
			if _timer <= 0.0 or global_position.distance_to(target_point) < 3.0:
				_timer = _rng.randf_range(2.0, 5.0)
				target_point = home + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf() * wander_radius
			_move_to(target_point, sp[0], delta)
		State.SCREAM:
			velocity = Vector2.ZERO
			_timer -= delta
			if _timer <= 0.0:
				var p: Node2D = room.player if room else null
				if p and p.hp > 0 and global_position.distance_to(p.global_position) <= Perception.join_px:
					chase(p.global_position)
				else:
					state = State.INVESTIGATE
					_timer = 0.0
		State.INVESTIGATE:
			if global_position.distance_to(target_point) > 4.0:
				_move_to(target_point, sp[1], delta)
			else:
				velocity = Vector2.ZERO
				_timer += delta
				if _timer >= INVESTIGATE_WAIT_S:
					_give_up()
		State.CHASE:
			if global_position.distance_to(target_point) > 3.0:
				_move_to(target_point, sp[2], delta)
			else:
				velocity = Vector2.ZERO
			if _lose_t >= LOSE_AFTER_S:
				_give_up()


func _move_to(point: Vector2, speed: float, delta := 0.0) -> void:
	var v := next_point(point, delta) - global_position
	if v.length() < 1.0 or speed <= 0.0:
		velocity = Vector2.ZERO
		return
	facing = v.normalized()
	velocity = facing * speed + separation() * speed
	var before := global_position
	move_and_slide()
	if state == State.WANDER and global_position.distance_to(before) < speed * 0.004:
		_timer = 0.0  # preso na parede: escolhe outro destino


## Próximo ponto rumo a point: o próprio point com linha livre; senão o próximo ponto do
## caminho em volta das paredes (refeito se o destino mudou ou a cada PATH_REFRESH_S).
func next_point(point: Vector2, delta := 0.0) -> Vector2:
	var nav: NavGrid = room.get(&"nav") if room else null
	if nav == null or nav.clear(global_position, point):
		_path = PackedVector2Array()
		return point
	_path_age += delta
	if _path.is_empty() or _path_goal.distance_to(point) > PATH_GOAL_MOVE_PX or _path_age > PATH_REFRESH_S:
		_path = nav.path(global_position, point)
		_path_goal = point
		_path_age = 0.0
	while _path.size() > 1 and (global_position.distance_to(_path[0]) < 3.0 or nav.clear(global_position, _path[1])):
		_path.remove_at(0)
	return _path[0] if not _path.is_empty() else point


## Empurrão para longe de outros infectados a menos de spacing_px (não se empilham; QA A3).
func separation() -> Vector2:
	var out := Vector2.ZERO
	if room == null or spacing_px <= 0.0:
		return out
	for o in room.infected_list():
		if o == self or not is_instance_valid(o):
			continue
		var away: Vector2 = global_position - o.global_position
		var d := away.length()
		if d < spacing_px:
			out += (away / d if d > 0.01 else Vector2.from_angle(get_instance_id() % 628 / 100.0)) * (1.0 - d / spacing_px)
	return out.limit_length(1.0)


## Jogador caído: para; perto dele (DEAD_GAP_PX), sai de cima (stand_off_dir).
func _stand_off(player: Node2D) -> void:
	var away := global_position - player.global_position
	if away.length() >= DEAD_GAP_PX:
		velocity = Vector2.ZERO
		return
	velocity = stand_off_dir(away) * STAND_OFF_SPEED
	move_and_slide()


## Direção (mundo) para sair de perto do corpo: para longe; se está na frente dele (mais
## profundo na tela), de lado na tela, para não cobrir quem caiu.
static func stand_off_dir(away: Vector2) -> Vector2:
	var side := Vector2(1.0, -1.0).normalized()  # direita na tela
	var d := away.normalized() if away.length() > 0.01 else side
	var depth := (d.x + d.y) * 0.5
	if depth > 0.0:
		d -= Vector2(depth, depth)
		d = d.normalized() if d.length() > 0.05 else side
	return d


func _give_up() -> void:
	_lose_t = 0.0
	_timer = 0.0
	_suspect_t = 0.0
	home = global_position
	state = idle_state()


## Estado calmo (repouso): rest_state se definido; senão corredor parado e os outros vagando.
func idle_state() -> State:
	if rest_state >= 0:
		return rest_state as State
	return State.IDLE if kind == &"runner" else State.WANDER


func _start_scream() -> void:
	screamed = true
	state = State.SCREAM
	_timer = SCREAM_S
	var r := float(stats.get("scream_px", 200))
	NoiseEmitter.broadcast(self, global_position, r, self)


func _moan_tick(delta: float) -> void:
	if _moan_show > 0.0:
		_moan_show = maxf(0.0, _moan_show - delta)
		_reveal.modulate.a = _moan_show / MOAN_SHOW_S
		_reveal.visible = _moan_show > 0.0
	if (economy and not in_turn) or is_wounded():
		return
	_moan_t -= delta
	if _moan_t <= 0.0:
		_moan_t = _rng.randf_range(MOAN_MIN_S, MOAN_MAX_S) * (0.6 if is_alert() else 1.0)
		moan()


## Gemido: onda visível curta e silhueta com olhos vermelhos, mesmo no escuro.
func moan() -> void:
	_moan_show = MOAN_SHOW_S
	_reveal.visible = true
	_reveal.modulate.a = 1.0
	if is_inside_tree():
		NoiseEmitter.spawn_ring(self, global_position, MOAN_RING_PX, Color(0.85, 0.85, 0.85, 0.5))
		if moan_audible():
			Audio.play("infectado_gemido", global_position)  # T-110: só perto do jogador


## T-110: o gemido toca só a até MOAN_AUDIBLE_PX do jogador.
func moan_audible() -> bool:
	var p: Variant = room.get(&"player") if room else null
	return p is Node2D and is_instance_valid(p) and global_position.distance_to(p.global_position) <= MOAN_AUDIBLE_PX


## Silhueta do gemido: o quadro atual do sprite escurecido e os olhos acesos, sem luz
## (aparece no escuro).
class _Reveal extends Node2D:
	const SILHOUETTE := Color(0.11, 0.11, 0.13)
	const EYE_GLOW := Color(0.6, 0.08, 0.04, 0.5)
	var owner_infected: Infected

	func _ready() -> void:
		var m := CanvasItemMaterial.new()
		m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD  # clareia no escuro sem apagar a luz
		material = m
		visible = false
		z_index = 1

	func _draw() -> void:
		var s := owner_infected.sprite
		if s == null:
			return
		if s.flip_h:  # direções espelhadas (sw, w, nw): espelha em torno do pé
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
		var tex := s.sprite_frames.get_frame_texture(s.animation, s.frame)
		if tex:
			draw_texture(tex, s.offset, SILHOUETTE)
		var eyes: Array = SpriteSheet.pixels_with(owner_infected.sheet, s.animation, Infected.EYE_COLORS)
		if s.frame >= eyes.size():
			return
		for px in eyes[s.frame]:
			var p: Vector2 = px[0]
			draw_rect(Rect2(p - Vector2.ONE, Vector2(3, 3)), EYE_GLOW)
		for px in eyes[s.frame]:
			draw_rect(Rect2(px[0], Vector2.ONE), Color(1.0, 0.25, 0.15) if px[1].r > 0.8 else Color(0.85, 0.12, 0.08))
