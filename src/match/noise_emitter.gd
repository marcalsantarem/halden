class_name NoiseEmitter
extends Node2D
## Barulho no mundo (GDD 4.3): avisa quem está no grupo "hears_noise" (método hear)
## e desenha a onda branca no nó do grupo "noise_rings". Use como filho (emit_noise)
## ou direto pela função static broadcast.

signal noise_made(origin: Vector2, radius: float)

const LISTENERS := &"hears_noise"
const RING_LAYER := &"noise_rings"
const RUN_STEP_PX := 85.0
const SHOT_PX := 200.0


## Faz barulho na posição deste nó.
func emit_noise(radius: float) -> void:
	broadcast(self, global_position, radius, get_parent())
	noise_made.emit(global_position, radius)


## Avisa os ouvintes e desenha a onda. source não ouve o próprio barulho.
static func broadcast(ctx: Node, origin: Vector2, radius: float, source: Node = null, ring := true) -> void:
	if ctx == null or not ctx.is_inside_tree():
		return
	var tree := ctx.get_tree()
	for n in tree.get_nodes_in_group(LISTENERS):
		if n != source and n.has_method(&"hear"):
			n.hear(origin, radius, source)
	if ring:
		spawn_ring(ctx, origin, radius)


## Só a onda visível (ex.: gemido), sem alertar ninguém.
static func spawn_ring(ctx: Node, origin: Vector2, radius: float, color := Color(1, 1, 1, 0.9)) -> void:
	var layer := ctx.get_tree().get_first_node_in_group(RING_LAYER)
	if layer == null:
		return
	var r := NoiseRing.new()
	r.max_radius = radius
	r.color = color
	r.position = origin
	layer.add_child(r)
