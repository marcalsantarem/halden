class_name Infected
extends CharacterBody2D
## Infectado na exploração (GDD 4.3, 4.4, 5): comum vaga, ouve, persegue e desiste;
## corredor fica parado até ouvir/perceber, grita e corre. Gemido periódico revela a
## silhueta no escuro. Longe do jogador entra em modo econômico (GDD 10.4).
## No modo turno (in_turn) para; o TurnController move e aplica dano.

signal downed(infected: Infected)

enum State { WANDER, IDLE, INVESTIGATE, CHASE, SCREAM }

@export var kind: StringName = &"common"  # &"common" ou &"runner"
@export var wander_radius := 56.0

const RADIUS := 5.0
const ECONOMY_PX := 420.0  # além disso: sem perseguição nem visão
const ECONOMY_EVERY := 6  # quadros de física por atualização no modo econômico
const LOSE_AFTER_S := 4.0  # sem ver o jogador por isso: desiste
const INVESTIGATE_WAIT_S := 3.0
const SCREAM_S := 0.7
const MOAN_MIN_S := 4.0
const MOAN_MAX_S := 9.0
const MOAN_SHOW_S := 1.3
const MOAN_RING_PX := 44.0
## Velocidades em px/s: [vagar, ir ao barulho, perseguir].
const SPEEDS := {&"common": [14.0, 32.0, 44.0], &"runner": [0.0, 96.0, 104.0]}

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


func _ready() -> void:
	add_to_group(&"infected")
	add_to_group(NoiseEmitter.LISTENERS)
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	_reveal = _Reveal.new()
	_reveal.owner_infected = self
	add_child(_reveal)
	_rng.randomize()
	home = global_position if is_inside_tree() else position
	target_point = home
	state = State.IDLE if kind == &"runner" else State.WANDER
	_moan_t = _rng.randf_range(1.0, MOAN_MAX_S)
	if stats.is_empty():
		setup({})


## Números do combate para este tipo (CombatData.enemies[kind]).
func setup(enemy: Dictionary) -> void:
	if not enemy.is_empty():
		stats = enemy
	elif stats.is_empty():
		stats = {"pattern": String(kind), "hp": 30, "step_px": 40, "damage": 15}
	max_hp = int(stats.get("hp", 30))
	hp = max_hp


func is_alert() -> bool:
	return state == State.INVESTIGATE or state == State.CHASE or state == State.SCREAM


func is_chasing() -> bool:
	return state == State.CHASE


## Ouve um barulho (NoiseEmitter): fica alerta e vai até a origem.
func hear(origin: Vector2, radius: float, source: Node) -> void:
	if hp <= 0 or not Perception.hears(global_position.distance_to(origin), radius):
		return
	if state == State.CHASE:
		if source != null and source.is_in_group(&"player"):
			target_point = origin
		return
	target_point = origin
	lost_track = false
	if kind == &"runner" and not screamed and not in_turn:
		_start_scream()
	elif state != State.SCREAM:
		state = State.INVESTIGATE
		_timer = 0.0


## Começa a perseguir o jogador (viu ou foi puxado para a luta).
func chase(point: Vector2) -> void:
	target_point = point
	lost_track = false
	_lose_t = 0.0
	state = State.CHASE


## Perde o rastro (Ficar quieto) e vai ao último barulho.
func lose_track(point: Vector2) -> void:
	target_point = point
	lost_track = true
	state = State.INVESTIGATE
	_timer = 0.0


## Derrubado: some (decisão 14).
func knock_down() -> void:
	hp = 0
	in_encounter = false
	remove_from_group(&"infected")
	remove_from_group(NoiseEmitter.LISTENERS)
	downed.emit(self)
	queue_free()


func _physics_process(delta: float) -> void:
	_moan_tick(delta)
	if in_turn or hp <= 0:
		velocity = Vector2.ZERO
		return
	var player: Node2D = room.player if room else null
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


func _perceive(player: Node2D, delta: float) -> void:
	if player.hp <= 0:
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
	var lit: bool = player.flashlight_lights(global_position)
	if Perception.notices(dist, player.flashlight_on, lit, los, room.night):
		target_point = player.global_position
		if kind == &"runner" and not screamed:
			_start_scream()
		else:
			chase(player.global_position)


func _act(delta: float) -> void:
	var sp: Array = SPEEDS.get(kind, SPEEDS[&"common"])
	match state:
		State.IDLE:
			velocity = Vector2.ZERO
		State.WANDER:
			_timer -= delta
			if _timer <= 0.0 or global_position.distance_to(target_point) < 3.0:
				_timer = _rng.randf_range(2.0, 5.0)
				target_point = home + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf() * wander_radius
			_move_to(target_point, sp[0])
		State.SCREAM:
			velocity = Vector2.ZERO
			_timer -= delta
			if _timer <= 0.0:
				var p: Node2D = room.player if room else null
				if p and p.hp > 0 and global_position.distance_to(p.global_position) <= Perception.JOIN_PX:
					chase(p.global_position)
				else:
					state = State.INVESTIGATE
					_timer = 0.0
		State.INVESTIGATE:
			if global_position.distance_to(target_point) > 4.0:
				_move_to(target_point, sp[1])
			else:
				velocity = Vector2.ZERO
				_timer += delta
				if _timer >= INVESTIGATE_WAIT_S:
					_give_up()
		State.CHASE:
			if global_position.distance_to(target_point) > 3.0:
				_move_to(target_point, sp[2])
			else:
				velocity = Vector2.ZERO
			if _lose_t >= LOSE_AFTER_S:
				_give_up()


func _move_to(point: Vector2, speed: float) -> void:
	var v := point - global_position
	if v.length() < 1.0 or speed <= 0.0:
		velocity = Vector2.ZERO
		return
	facing = v.normalized()
	velocity = facing * speed
	var before := global_position
	move_and_slide()
	if state == State.WANDER and global_position.distance_to(before) < speed * 0.004:
		_timer = 0.0  # preso na parede: escolhe outro destino
	queue_redraw()


func _give_up() -> void:
	_lose_t = 0.0
	_timer = 0.0
	home = global_position
	state = State.IDLE if kind == &"runner" else State.WANDER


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
	if economy and not in_turn:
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


func _body_color() -> Color:
	return Color(0.42, 0.3, 0.27) if kind == &"runner" else Color(0.36, 0.42, 0.33)


func _draw() -> void:
	draw_circle(Vector2(0, 1), RADIUS, _body_color())
	draw_circle(Vector2(0, -3), 3.0, Color(0.55, 0.6, 0.5))
	_draw_eyes(self, facing, Color(1, 0.12, 0.08))


static func _draw_eyes(ci: CanvasItem, dir: Vector2, color: Color) -> void:
	var f := Vector2(dir.x, maxf(dir.y, -0.2)).normalized()
	var side := Vector2(-f.y, f.x)
	var c := Vector2(0, -3) + f * 1.5
	ci.draw_rect(Rect2((c + side * 1.4).floor(), Vector2.ONE), color)
	ci.draw_rect(Rect2((c - side * 1.4).floor(), Vector2.ONE), color)


## Silhueta do gemido: sem luz, aparece no escuro.
class _Reveal extends Node2D:
	var owner_infected: Infected

	func _ready() -> void:
		var m := CanvasItemMaterial.new()
		m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = m
		visible = false
		z_index = 1

	func _process(_delta: float) -> void:
		if visible:
			queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2(0, 1), Infected.RADIUS, Color(0.13, 0.13, 0.15))
		draw_circle(Vector2(0, -3), 3.0, Color(0.16, 0.16, 0.18))
		Infected._draw_eyes(self, owner_infected.facing, Color(1, 0.15, 0.1))
