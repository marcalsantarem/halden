class_name IsoActorView
extends Node2D
## Desenho do ator (jogador/infectado) na sala iso (T-045), separado do corpo lógico: é filho
## do corpo (que fica no mundo) com a inversa da base da projeção, então tudo aqui desenha em
## px de TELA com o pé em (0, 0), sem distorção. attach() traz para cá o sprite e outros
## desenhos do corpo (ex.: silhueta do gemido); luzes e colisão ficam no corpo (projetados).
## O corpo continua animando o sprite em 4 sentidos (as diagonais da tela).
##
## Pontos de extensão (AG01, T-048):
## - dir8 (IsoMath.dir8: 0 = direita ... 2 = baixo ... 6 = cima), calculado da mira (jogador
##   mirando) ou do deslocamento projetado na tela; sinal direction_changed e apply_direction()
##   (sobrescreva; padrão não faz nada). Para animar em 8 sentidos, ponha um sprite próprio
##   aqui e esconda o do corpo (sprite.visible = false).
## - z_index do corpo = profundidade iso (IsoMath.z_for), atualizado a cada quadro.

signal direction_changed(dir8: int)

const NODE_NAME := &"IsoView"
const CHEST := Vector2(0, -20)  # tracinho da mira na altura do peito (como o 2D)
const AIM_COLOR := Color(0.12, 0.12, 0.14)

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
	return v


func _process(_delta: float) -> void:
	if not is_instance_valid(actor):
		return
	actor.z_index = IsoMath.z_for(actor.global_position)
	var d := IsoMath.dir8(screen_facing(), dir8)
	if d != dir8:
		dir8 = d
		apply_direction(d)
		direction_changed.emit(d)
	var lamp: Variant = actor.get(&"flashlight")
	if lamp is Light2D and actor.has_method(&"flashlight_origin"):
		# Facho sai da mão desenhada (offset de tela de data/luz.json levado ao mundo).
		lamp.position = IsoMath.to_world(actor.flashlight_origin())
	if &"aim_angle" in actor:
		queue_redraw()


## Para onde o ator olha, na tela: a mira (se mirando) ou o último deslocamento projetado.
func screen_facing() -> Vector2:
	var w := Vector2.ZERO
	var pos := actor.global_position
	if actor.has_method(&"is_aiming") and actor.is_aiming():
		w = Vector2.from_angle(actor.aim_angle)
	elif _last_pos != Vector2.INF and pos.distance_squared_to(_last_pos) > 0.0004:
		w = pos - _last_pos
	_last_pos = pos
	return IsoMath.to_screen(w)


## Gancho do AG01 (T-048): direção em 8 sentidos mudou. Padrão: nada (o corpo anima em 4).
func apply_direction(_d: int) -> void:
	pass


func _draw() -> void:
	if not (&"aim_angle" in actor) or actor.get(&"fallen") or actor.get(&"hp") <= 0:
		return
	# Mira do jogador em px de tela: direção do mundo projetada.
	var dir := IsoMath.to_screen(Vector2.from_angle(actor.aim_angle)).normalized()
	draw_line(CHEST + dir * 8.0, CHEST + dir * 13.0, AIM_COLOR, 1.0)
