class_name IsoActorView
extends Node2D
## Desenho do ator (jogador/infectado) na sala iso (T-045), separado do corpo lógico: é filho
## do corpo (que fica no mundo) com a inversa da base da projeção, então tudo aqui desenha em
## px de TELA com o pé em (0, 0), sem distorção. attach() traz para cá o sprite e outros
## desenhos do corpo (ex.: silhueta do gemido); luzes e colisão ficam no corpo (projetados).
##
## 8 direções (T-048): attach() troca a folha do corpo pela folha iso (SpriteSheet.ISO_SHEETS)
## e liga actor.dir8; a vista escolhe a direção pelo olhar do corpo (actor.look: mira ou
## movimento, no mundo) projetado na tela, em setores do chão com histerese
## (IsoMath.dir8_ground), e o corpo anima com SpriteSheet.apply_iso (sw/w/nw espelhados).
## - dir8 (0 = direita ... 2 = baixo ... 6 = cima), sinal direction_changed e apply_direction().
## - z_index do corpo = profundidade iso (IsoMath.z_for), atualizado a cada quadro.
## - Lanterna: sai da lente desenhada (offset de tela por direção, data/luz.json
##   "origem_lanterna_iso"), levada ao mundo; se uma parede ficar no meio, vem até ela.
## - Sombra (T-050, decisão 33): elipse no pé desenhada aqui, sob o corpo (o sprite iso não
##   traz sombra); mesma pegada da sombra dos provisórios antigos (14×6 px na tela).

signal direction_changed(dir8: int)

const NODE_NAME := &"IsoView"
const CHEST := Vector2(0, -20)  # tracinho da mira na altura do peito (como o 2D)
const AIM_COLOR := Color(0.12, 0.12, 0.14)
const SHADOW_COLOR := Color(0.102, 0.094, 0.078, 0.8)  # 1a1814 (contorno), quase opaca
const SHADOW_RADII := Vector2(7.5, 3.0)  # semieixos na tela (chão 2:1), centro no pé

static var _shadow_rects: Array = []

var actor: Node2D
var dir8 := 2
var _last_pos := Vector2.INF


## Põe a vista no ator (uma só) e traz os desenhos dele para a tela. O próprio desenho do
## corpo (_draw, ex.: mira do 2D) fica invisível.
static func attach(a: Node2D) -> IsoActorView:
	var old := a.get_node_or_null(NodePath(NODE_NAME))
	if old is IsoActorView:
		return old
	var v := IsoActorView.new()
	v.name = NODE_NAME
	v.actor = a
	v.transform = IsoMath.inverse_basis()
	a.add_child(v)
	for c in a.get_children():
		if c != v and c is CanvasItem and not (c is Light2D) and not (c is CollisionShape2D) \
				and not (c is CollisionPolygon2D):
			c.reparent(v, false)
	a.self_modulate.a = 0.0
	a.z_index = IsoMath.z_for(a.global_position if a.is_inside_tree() else a.position)
	v.use_iso_sheet()
	return v


## Troca a folha 2D do corpo pela iso e liga as 8 direções (dir8 do corpo ≥ 0).
func use_iso_sheet() -> void:
	if not (&"dir8" in actor) or not (&"sheet" in actor):
		return
	var iso: String = SpriteSheet.ISO_SHEETS.get(actor.sheet, actor.sheet)
	actor.sheet = iso
	var look: Variant = actor.get(&"look")
	if look is Vector2:
		dir8 = IsoMath.dir8_ground(IsoMath.to_screen(look), dir8)
	actor.dir8 = dir8
	var s: Variant = actor.get(&"sprite")
	if s is AnimatedSprite2D:
		SpriteSheet.set_sheet(s, iso)
		s.animation = SpriteSheet.iso_anim_for(false, dir8)
		SpriteSheet.apply_iso(s, false, dir8)


func _process(_delta: float) -> void:
	if not is_instance_valid(actor):
		return
	actor.z_index = IsoMath.z_for(actor.global_position)
	var dead: bool = actor.get(&"fallen") == true or (actor.get(&"hp") is int and actor.get(&"hp") <= 0)
	var d := dir8 if dead else IsoMath.dir8_ground(screen_facing(), dir8)
	if d != dir8:
		dir8 = d
		apply_direction(d)
		direction_changed.emit(d)
	place_flashlight()
	if &"aim_angle" in actor:
		queue_redraw()


## Facho sai da lente desenhada: offset de tela de data/luz.json levado ao mundo. Com parede
## entre o pé e esse ponto (ex.: de costas para a parede), o facho vem até a parede.
func place_flashlight() -> void:
	var lamp: Variant = actor.get(&"flashlight")
	if not (lamp is Light2D) or not actor.has_method(&"flashlight_origin"):
		return
	var off := IsoMath.to_world(actor.flashlight_origin())
	var room: Variant = actor.get(&"room")
	if room is Object and is_instance_valid(room) and room.has_method(&"move_actor"):
		var foot := actor.global_position if actor.is_inside_tree() else actor.position
		off = room.move_actor(actor, foot + off) - foot
	lamp.position = off


## Para onde o ator olha, na tela: actor.look (mundo) projetado; sem ele, a mira (se mirando)
## ou o último deslocamento projetado.
func screen_facing() -> Vector2:
	var look: Variant = actor.get(&"look")
	if look is Vector2:
		return IsoMath.to_screen(look)
	var w := Vector2.ZERO
	var pos := actor.global_position
	if actor.has_method(&"is_aiming") and actor.is_aiming():
		w = Vector2.from_angle(actor.aim_angle)
	elif _last_pos != Vector2.INF and pos.distance_squared_to(_last_pos) > 0.0004:
		w = pos - _last_pos
	_last_pos = pos
	return IsoMath.to_screen(w)


## Direção em 8 sentidos mudou: o corpo passa a animar nela (já neste quadro).
func apply_direction(d: int) -> void:
	if not (&"dir8" in actor):
		return
	actor.dir8 = d
	var s: Variant = actor.get(&"sprite")
	if s is AnimatedSprite2D and s.sprite_frames and s.sprite_frames.has_animation(SpriteSheet.iso_anim_for(false, d)):
		SpriteSheet.apply_iso(s, String(s.animation).begins_with("walk_"), d)


## Linhas de pixels da elipse da sombra, relativas ao pé (pixel dentro se o centro cai nela).
static func shadow_rects() -> Array:
	if _shadow_rects.is_empty():
		var rx := ceili(SHADOW_RADII.x)
		var ry := ceili(SHADOW_RADII.y)
		for y in range(-ry, ry):
			var cy := (y + 0.5) / SHADOW_RADII.y
			var x0 := 999
			var x1 := -999
			for x in range(-rx, rx):
				var cx := (x + 0.5) / SHADOW_RADII.x
				if cx * cx + cy * cy <= 1.0:
					x0 = mini(x0, x)
					x1 = maxi(x1, x)
			if x1 >= x0:
				_shadow_rects.append(Rect2(x0, y, x1 - x0 + 1, 1))
	return _shadow_rects


func _draw() -> void:
	# Sombra primeiro: os filhos (sprite) desenham por cima.
	for r in shadow_rects():
		draw_rect(r, SHADOW_COLOR)
	if not (&"aim_angle" in actor) or actor.get(&"fallen") or actor.get(&"hp") <= 0:
		return
	# Mira do jogador em px de tela: direção do mundo projetada.
	var dir := IsoMath.to_screen(Vector2.from_angle(actor.aim_angle)).normalized()
	draw_line(CHEST + dir * 8.0, CHEST + dir * 13.0, AIM_COLOR, 1.0)
