class_name Player
extends CharacterBody2D
## Protagonista na exploração: andar/correr (GDD 4.1), mira pelo mouse ou de fora
## (aim_external/aim_external_dir: joystick, alvo do toque),
## lanterna em cone (GDD 4.2) e passos de corrida que fazem barulho (GDD 4.3).
## No modo turno (in_turn) fica parado; o TurnController mexe nos números.
## Animações (T-056): base idle/walk/run/aim; ações de uma vez (shoot, reload, melee, push,
## use, hit) por play_action, que voltam à base ao terminar; death na queda (fica no fim).
## T-100: agachar (ação "crouch", tecla C; botão de toque AGACHAR): anda devagar, sem barulho, e os
## infectados o veem de mais perto; correr levanta. Andar normal também não faz barulho; correr sim.

const WALK_SPEED := 72.0
const CROUCH_SPEED := 38.0
## Agachado sem animação própria na folha (T-116: crouch/crouch_walk): sprite achatado do pé.
const CROUCH_SCALE := Vector2(1.0, 0.82)
const CROUCH_ACTION := &"crouch"
const CROUCH_KEY := KEY_C
const RUN_SPEED := 114.0
const STEP_INTERVAL_S := 0.32
const RADIUS := 5.0
const FALL_S := 0.45  # queda na morte sem a animação death (QA A5)
const FALL_ANGLE := PI / 2.0
const FALL_TINT := Color(0.45, 0.4, 0.4)
## Toque (QA H10): mira por direção parada há isso (joystick direito solto) e andando, a
## lanterna passa a seguir a caminhada.
const WALK_AIM_AFTER_S := 0.4

# Números do combate (CombatData sobrescreve em setup).
var max_hp := 100
var hp := 100
var aim_level := 0
var mag := 6
var mag_capacity := 6
var reserve := 18
var bandages := 2
var medkits := 1
## Armas que o jogador tem (ids de CombatData.weapons) e a arma em mãos (decisão 25).
var weapons: Array[StringName] = [&"pistol", &"knife"]
var equipped: StringName = &"pistol"
var heal_amounts := {&"bandage": 35, &"medkit": 75}  # CombatData.items[id].heal

## Curou fora da luta (use_item): item e quanto subiu.
signal healed(item: StringName, amount: int)
## Trocou a arma em mãos (equip).
signal weapon_changed(weapon_id: StringName)
## Tentou acender a lanterna sem ter uma (T-061).
signal flashlight_missing
## Agachou/levantou (T-100).
signal crouch_changed(on: bool)

var running := false
## Agachado (T-100): devagar e silencioso; visto de mais perto.
var crouching := false
## Tem a lanterna (T-061: a CAMPANHA começa sem; acha no porta-luvas). Sem ela, F não acende.
var has_flashlight := true
var flashlight_on := true
## Travado lendo (diálogo/documento aberto): não anda nem usa a lanterna.
var locked := false
var flashlight_range := Perception.FLASHLIGHT_RANGE_PX  # alcance do facho (data/luz.json)
var aim_angle := 0.0
var in_turn := false
var aimed := false  # bônus de Mirar guardado para o próximo tiro
var grabbed_by: Node2D = null
## Mira vinda de fora (toque): enquanto ligada, o mouse não mexe na mira.
var external_aim := false
var _ext_point := Vector2.ZERO
var _ext_dir := Vector2.ZERO  # se não zero, mira nesta direção (vale mesmo andando)
var _ext_input := Vector2.ZERO  # última direção recebida de fora (mundo, normalizada)
var _ext_still_t := 0.0  # há quanto tempo a direção de fora não muda
var room: Node = null  # mundo (has_los etc.); pode ser nulo em teste

var flashlight: PointLight2D
var glow: PointLight2D
var sprite: AnimatedSprite2D
var _step_t := 0.0
var _last_pos := Vector2.ZERO
var _tween_speed := 0.0
var _tween_hold := 0.0
var _tween_step := Vector2.ZERO
## Direção em 8 sentidos (IsoMath.dir8: 0 = e ... 2 = s ... 6 = n) que a IsoActorView escolhe.
var dir8 := 2
## Folha do sprite (a silhueta e a vista usam a mesma).
var sheet := SpriteSheet.PROTAGONIST
## Para onde o corpo olha no mundo (mira ou movimento; último não nulo): a vista iso usa.
var look := Vector2.DOWN
var fallen := false  # caído (morte)
## Ação de uma vez tocando agora (base da tag, ex.: "shoot"); vazio = animação base.
var action_anim := ""


func _ready() -> void:
	ensure_crouch_action()
	add_to_group(&"player")
	collision_layer = 2
	collision_mask = 1 | 4
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	sprite = SpriteSheet.make_sprite(sheet)
	add_child(sprite)
	_last_pos = position
	var cfg := LightConfig.get_default()
	var lan: Dictionary = cfg["lanterna"]
	var pen: Dictionary = cfg["penumbra"]
	var shadows := LightConfig.shadows(cfg)
	flashlight_range = float(lan["alcance_px"])
	flashlight = PointLight2D.new()
	flashlight.texture = LightTextures.cone(Perception.FLASHLIGHT_HALF_ANGLE, float(lan["queda"]))
	flashlight.texture_scale = flashlight_range * 2.0 / LightTextures.SIZE
	flashlight.color = LightConfig.color(lan["cor"])
	flashlight.energy = float(lan["energia"])
	flashlight.shadow_enabled = shadows
	flashlight.range_item_cull_mask = 3  # 2: paredes, iluminadas sem sombra
	add_child(flashlight)
	glow = PointLight2D.new()  # penumbra em volta do jogador: ele sempre visível
	glow.texture = LightTextures.radial()
	glow.texture_scale = float(pen["raio_px"]) * 2.0 / 128.0
	glow.color = LightConfig.color(pen["cor"])
	glow.energy = float(pen["energia"])
	glow.shadow_enabled = shadows
	glow.range_item_cull_mask = 3
	add_child(glow)
	_apply_flashlight()


## Lê vida, munição, itens e armas do CombatData.
## loadout: bloco de inventário inicial ("resources" = sala de teste; "start_act1" = começo do Ato I).
func setup(data: Dictionary, loadout := "resources") -> void:
	var p: Dictionary = data.get("player", {})
	max_hp = int(p.get("hp", max_hp))
	hp = max_hp
	aim_level = int(p.get("aim_level", 0))
	var rev: Dictionary = data.get("weapons", {}).get("pistol", {})
	mag_capacity = int(rev.get("capacity", mag_capacity))
	var res: Dictionary = data.get(loadout, {})
	mag = mini(int(res.get("loaded", mag)), mag_capacity)
	reserve = int(res.get("reserve", reserve))
	bandages = int(res.get("bandage", bandages))
	medkits = int(res.get("medkit", medkits))
	if res.has("weapons"):
		weapons.clear()
		for w in res["weapons"]:
			weapons.append(StringName(w))
	equipped = StringName(res.get("equipped", weapons[0] if not weapons.is_empty() else &""))
	if not weapons.has(equipped):
		equipped = &""  # sem arma em mãos (começo do Ato I, decisão 28)
	var items: Dictionary = data.get("items", {})
	for it in heal_amounts.keys():
		if items.has(String(it)):
			heal_amounts[it] = CombatRules.heal_amount(items, it)


# --- Inventário e arma em mãos ---

## Quantos tem do item de cura (&"bandage" ou &"medkit").
func item_count(item: StringName) -> int:
	match item:
		&"bandage":
			return bandages
		&"medkit":
			return medkits
	return 0


## Itens de cura que dá para usar agora (vida abaixo do máximo), curativo antes de kit.
func usable_heals() -> Array[StringName]:
	var out: Array[StringName] = []
	if hp <= 0 or hp >= max_hp:
		return out
	for it: StringName in [&"bandage", &"medkit"]:
		if item_count(it) > 0:
			out.append(it)
	return out


## Gasta 1 do item e cura (sem passar do máximo). Retorna quanto subiu; 0 se não deu.
## Não checa a vez: na luta use TurnController.do_action(&"item"); fora dela, use_item.
func consume_heal(item: StringName) -> int:
	if not usable_heals().has(item):
		return 0
	if item == &"medkit":
		medkits -= 1
	else:
		bandages -= 1
	var before := hp
	hp = CombatRules.heal(hp, max_hp, int(heal_amounts.get(item, 0)))
	return hp - before


## Cura fora da luta (exploração, tecla Q). item vazio = padrão (curativo antes de kit).
## Retorna quanto subiu (0: na luta, morto, vida cheia ou sem o item).
func use_item(item: StringName = &"") -> int:
	if in_turn:
		return 0
	var usable := usable_heals()
	if usable.is_empty():
		return 0
	if item == &"":
		item = usable[0]
	var amount := consume_heal(item)
	if amount > 0:
		play_action(&"use")
		healed.emit(item, amount)
	return amount


## Põe a arma em mãos (só uma que o jogador tem). Troca livre: não gasta a vez.
## &"" guarda a arma: fica sem arma em mãos (Atacar indisponível, motivo no_weapon).
func equip(weapon_id: StringName) -> bool:
	if hp <= 0 or (weapon_id != &"" and not weapons.has(weapon_id)):
		return false
	if equipped != weapon_id:
		equipped = weapon_id
		weapon_changed.emit(weapon_id)
	return true


## Ganha uma arma (ex.: pé de cabra achado na floresta). Não troca a arma em mãos.
func add_weapon(weapon_id: StringName) -> void:
	if not weapons.has(weapon_id):
		weapons.append(weapon_id)


func _physics_process(delta: float) -> void:
	if hp > 0:
		aim_at(_aim_point())
	if in_turn or hp <= 0 or locked:
		velocity = Vector2.ZERO
		running = false
		return
	var dir := input_to_world(Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down"))
	var want_run := Input.is_action_pressed(&"run") and dir != Vector2.ZERO
	if want_run and crouching:
		set_crouch(false)  # correr levanta
	running = want_run
	velocity = dir * move_speed()
	follow_walk(dir, delta)
	move_and_slide()
	var noise := footstep_noise()
	if noise > 0.0:
		_step_t -= delta
		if _step_t <= 0.0:
			_step_t = STEP_INTERVAL_S
			NoiseEmitter.broadcast(self, global_position, noise, self)
	else:
		_step_t = 0.0


## Raio do barulho dos passos agora: só correndo (andar e agachado são silenciosos).
func footstep_noise() -> float:
	return NoiseEmitter.RUN_STEP_PX if running else 0.0


func _process(delta: float) -> void:
	if hp <= 0 and not fallen:
		fall()
	# Velocidade da física; no modo turno, o deslocamento da animação do TurnController.
	var step := position - _last_pos
	_last_pos = position
	if step.length() > 0.01 and delta > 0.0:
		_tween_speed = step.length() / delta
		_tween_step = step
		_tween_hold = 0.12
	else:
		_tween_hold = maxf(0.0, _tween_hold - delta)
	var speed := velocity.length()
	var move := velocity
	if speed <= 0.0 and _tween_hold > 0.0:
		speed = _tween_speed
		move = _tween_step
	update_facing(move)
	update_animation(speed)


## Morte: animação death (fica no último quadro). Folha sem ela: o sprite tomba de lado em
## volta do pé e escurece.
func fall() -> void:
	fallen = true  # a vista para de desenhar a mira
	set_crouch(false)
	action_anim = ""
	if sprite == null:
		return
	if SpriteSheet.has_anim(sprite, "death"):
		sprite.speed_scale = 1.0
		SpriteSheet.play_anim(sprite, "death", dir8, true)
		return
	var side := -1.0 if sprite.flip_h else 1.0
	sprite.stop()
	if is_inside_tree():
		var tw := sprite.create_tween().set_parallel()
		tw.tween_property(sprite, ^"rotation", FALL_ANGLE * side, FALL_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(sprite, ^"self_modulate", FALL_TINT, FALL_S)
	else:
		sprite.rotation = FALL_ANGLE * side
		sprite.self_modulate = FALL_TINT


## Mirando (turno, mira de fora ou Mirar guardado) a mira manda; senão o movimento.
## Parado e sem mirar, mantém a última direção.
func is_aiming() -> bool:
	return in_turn or external_aim or aimed


func update_facing(move: Vector2) -> void:
	if hp <= 0:
		return
	var v := Vector2.from_angle(aim_angle) if is_aiming() else move
	if v.length_squared() >= 0.0001:
		look = v


## Origem do facho relativa ao pé para a direção atual (mão com a lanterna, data/luz.json),
## em px de TELA: a IsoActorView leva ao mundo e posiciona o facho.
func flashlight_origin() -> Vector2:
	return LightConfig.hand_offset(LightConfig.get_default(), dir8)


## Toca uma ação de uma vez (shoot, reload, melee, push, use, hit) na direção atual; ao
## terminar, volta à base. Retorna a duração (s); 0 se não tocou (morto ou sem a animação).
func play_action(anim: StringName) -> float:
	if sprite == null or fallen or hp <= 0 or not SpriteSheet.has_anim(sprite, anim):
		return 0.0
	action_anim = String(anim)
	sprite.speed_scale = 1.0
	SpriteSheet.play_anim(sprite, action_anim, dir8, true)
	return SpriteSheet.length_s(sprite, action_anim)


## Animação base: andando walk (correndo run); parado e mirando com a pistola aim; senão idle.
## Agachado (T-116): crouch_walk andando, crouch parado (mirar fica em pé, aim).
func base_anim(speed: float) -> String:
	var low := crouching and has_crouch_anim()
	if speed > 4.0 and hp > 0:
		if low and not running:
			return "crouch_walk"
		return "run" if running and SpriteSheet.has_anim(sprite, "run") else "walk"
	if is_aiming() and equipped == &"pistol" and SpriteSheet.has_anim(sprite, "aim"):
		return "aim"
	return "crouch" if low else "idle"


## A folha traz agachado parado e andando (T-116); sem elas, o sprite achata (CROUCH_SCALE).
func has_crouch_anim() -> bool:
	return SpriteSheet.has_anim(sprite, "crouch") and SpriteSheet.has_anim(sprite, "crouch_walk")


## Ação de uma vez até o fim (segue a direção); depois a base, no ritmo da velocidade.
func update_animation(speed: float) -> void:
	if sprite == null or fallen:
		return
	if action_anim != "":
		if SpriteSheet.base_of(sprite.animation) == action_anim and sprite.is_playing():
			SpriteSheet.play_anim(sprite, action_anim, dir8)
			return
		action_anim = ""
	var base := base_anim(speed)
	SpriteSheet.play_anim(sprite, base, dir8)
	match base:
		"walk":
			sprite.speed_scale = clampf(speed / WALK_SPEED, 0.4, 2.0)
		"run":
			sprite.speed_scale = clampf(speed / RUN_SPEED, 0.6, 1.6)
		"crouch_walk":
			sprite.speed_scale = clampf(speed / CROUCH_SPEED, 0.4, 2.0)
		_:
			sprite.speed_scale = 1.0


func _unhandled_input(event: InputEvent) -> void:
	if in_turn or hp <= 0 or locked:
		return
	if InputMap.has_action(CROUCH_ACTION) and event.is_action_pressed(CROUCH_ACTION):
		toggle_crouch()
	elif event.is_action_pressed(&"flashlight"):
		toggle_flashlight()
	elif event.is_action_pressed(&"heal"):
		use_item()


# --- Agachar (T-100) ---

## Ação "crouch" (tecla C) criada em tempo de execução se o projeto não a tiver. No turno a mesma
## tecla é Ficar quieto (como Shift: correr fora, fugir na luta).
static func ensure_crouch_action() -> void:
	if InputMap.has_action(CROUCH_ACTION):
		return
	InputMap.add_action(CROUCH_ACTION)
	var k := InputEventKey.new()
	k.physical_keycode = CROUCH_KEY
	InputMap.action_add_event(CROUCH_ACTION, k)


## Velocidade de andar agora: correndo, agachado ou normal.
func move_speed() -> float:
	if running:
		return RUN_SPEED
	return CROUCH_SPEED if crouching else WALK_SPEED


## Agacha/levanta (vivo; fora da luta). Retorna o estado final.
func set_crouch(on: bool) -> bool:
	if on and (hp <= 0 or in_turn):
		on = false
	if crouching != on:
		crouching = on
		if sprite:
			sprite.scale = CROUCH_SCALE if on and not has_crouch_anim() else Vector2.ONE
		crouch_changed.emit(on)
	return crouching


func toggle_crouch() -> bool:
	return set_crouch(not crouching)


## Mira num ponto do mundo até release_external_aim().
func aim_external(point: Vector2) -> void:
	external_aim = true
	_ext_point = point
	_ext_dir = Vector2.ZERO
	_ext_input = Vector2.ZERO
	aim_at(point)


## Mira numa direção (ex.: joystick direito) até release_external_aim(). Repetir a mesma
## direção não renova a mira: parada há WALK_AIM_AFTER_S, a caminhada manda (follow_walk).
func aim_external_dir(dir: Vector2) -> void:
	if dir == Vector2.ZERO:
		return
	external_aim = true
	var w := input_to_world(dir).normalized()
	if _ext_dir == Vector2.ZERO or not w.is_equal_approx(_ext_input):
		_ext_input = w
		_ext_dir = w
		_ext_still_t = 0.0
	aim_at(global_position + _ext_dir)


## Toque sem o joystick direito (QA H10): andando (dir no mundo) com a mira por direção
## parada há WALK_AIM_AFTER_S, a lanterna segue a caminhada.
func follow_walk(dir: Vector2, delta: float) -> void:
	if not external_aim or _ext_dir == Vector2.ZERO:
		return
	_ext_still_t += delta
	if dir != Vector2.ZERO and _ext_still_t >= WALK_AIM_AFTER_S:
		_ext_dir = dir.normalized()
		aim_at(global_position + _ext_dir)


## Vetor de entrada (na tela) → direção no mundo pela sala (TestRoom.input_to_world, projeção
## iso). Sem sala, igual.
func input_to_world(v: Vector2) -> Vector2:
	return room.input_to_world(v) if room != null and room.has_method(&"input_to_world") else v


## Volta a mirar pelo mouse.
func release_external_aim() -> void:
	external_aim = false
	_ext_dir = Vector2.ZERO
	_ext_input = Vector2.ZERO


func _aim_point() -> Vector2:
	if not external_aim:
		var m := get_global_mouse_position()
		return room.mouse_aim_point(m) if room != null and room.has_method(&"mouse_aim_point") else m
	return global_position + _ext_dir if _ext_dir != Vector2.ZERO else _ext_point


func aim_at(point: Vector2) -> void:
	var a := (point - global_position).angle()
	if not is_equal_approx(a, aim_angle):
		aim_angle = a
		if flashlight:
			flashlight.rotation = a
		queue_redraw()


func toggle_flashlight() -> void:
	if not has_flashlight:
		flashlight_on = false
		_apply_flashlight()
		flashlight_missing.emit()
		return
	flashlight_on = not flashlight_on
	_apply_flashlight()


func set_flashlight(on: bool) -> void:
	flashlight_on = on and has_flashlight
	_apply_flashlight()


## A lanterna ilumina o ponto (cone, alcance e sem parede no meio).
func flashlight_lights(point: Vector2) -> bool:
	if not flashlight_on:
		return false
	if not Perception.in_cone(global_position, aim_angle, point, flashlight_range):
		return false
	return room == null or room.has_los(global_position, point)


func _apply_flashlight() -> void:
	if flashlight:
		flashlight.enabled = flashlight_on
		flashlight.rotation = aim_angle

