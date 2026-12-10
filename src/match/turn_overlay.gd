extends Node2D
## Marcas no mundo durante o turno (temporário até a T-005): anéis das faixas
## em volta do jogador, alvo na cor do acerto e "fantasma" do recuo. No modo simples, só o alvo.

var room: Node


func setup(p_room: Node) -> void:
	room = p_room


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m
	z_index = 40


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if room == null or not room.turn.active:
		return
	var p: Player = room.player
	var o := p.global_position
	var classic: bool = not room.turn.is_simple()
	for r in ([CombatRules.NEAR_PX, CombatRules.MID_PX, CombatRules.FAR_PX] if classic else []):
		draw_arc(o, r, 0.0, TAU, 96, Color(1, 1, 1, 0.13), 1.0)
	var hud = room.hud
	var t: Node2D = hud.target
	if is_instance_valid(t) and room.turn.is_participant(t):
		var col: Color = hud.TIER_COLORS[room.turn.hit_tier_for(t)]
		draw_arc(t.global_position, 9.0, 0.0, TAU, 24, col, 1.0)
		draw_line(o, o + (t.global_position - o).limit_length(14.0), col, 1.0)
	if classic and room.turn.whose == &"player" and room.turn.available_actions().has(&"retreat"):
		var m: Vector2 = room.get_global_mouse_position()
		var dest: Vector2 = room.move_actor(p, o + (m - o).limit_length(48.0))
		draw_arc(dest, 4.0, 0.0, TAU, 12, Color(0.7, 0.8, 1.0, 0.35), 1.0)
