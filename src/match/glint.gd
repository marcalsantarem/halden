class_name Glint
extends Node2D
## Brilho de item e ponto de interesse (T-120, decisão 66): estrela de poucos pixels que acende e
## apaga a cada PERIOD s, com fase própria por objeto (pelo id). Filho do Interactable com a
## inversa da base da projeção (desenho em px de TELA, sem distorção), acima de tudo no mundo
## (Z) e sem luz (unshaded): aparece no escuro também, mas pequena e rápida.
## Quem brilha e quando é do Interactable (glints()); aqui some também em luta (turn.active).
## Funciona em qualquer mapa: o Interactable põe o brilho sozinho no _ready (attach).

const NODE_NAME := &"Glint"
const PERIOD := 2.0  # s entre dois brilhos do mesmo objeto
const FLASH := 0.4  # s aceso (sobe e desce)
const LIFT := Vector2(0, -8)  # acima do pé do objeto, px de tela
const ARM_PX := 3  # braço máximo da estrela (px de tela)
const COLOR := Color(1.0, 0.96, 0.82, 0.85)
const Z := 3450  # acima dos objetos (IsoMath.Z_MAX) e abaixo das ondas de som (TestRoom.RINGS_Z)

static var _unshaded: CanvasItemMaterial

var target: Node2D = null  # o Interactable
var phase := 0.0  # s somados ao relógio (0..PERIOD)
var level := 0.0  # intensidade desenhada agora (0..1)


## Põe o brilho no objeto (um só). Fase pelo id: objetos vizinhos não piscam juntos.
static func attach(obj: Node2D, id: StringName = &"") -> Glint:
	var old := obj.get_node_or_null(NodePath(NODE_NAME))
	if old is Glint:
		return old
	var g := Glint.new()
	g.name = NODE_NAME
	g.target = obj
	g.phase = phase_for(id)
	g.transform = IsoMath.inverse_basis()
	obj.add_child(g)
	return g


## Fase (s) estável pelo id.
static func phase_for(id: StringName) -> float:
	return float(absi(hash(String(id))) % 1000) / 1000.0 * PERIOD


## Intensidade no tempo t (s) com a fase: 0 apagado; sobe e desce (seno) durante FLASH.
static func intensity(t: float, ph: float) -> float:
	var local := fposmod(t + ph, PERIOD)
	return sin(PI * local / FLASH) if local < FLASH else 0.0


func _ready() -> void:
	if _unshaded == null:
		_unshaded = CanvasItemMaterial.new()
		_unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = _unshaded
	z_as_relative = false
	z_index = Z


## Deve aparecer agora: o objeto ainda brilha (glints) e não há luta.
func active() -> bool:
	if not is_instance_valid(target):
		return false
	if target.has_method(&"glints") and not target.glints():
		return false
	var room: Variant = target.get(&"room")
	if room is Object and is_instance_valid(room):
		var turn: Variant = room.get(&"turn")
		if turn is Object and is_instance_valid(turn) and bool(turn.get(&"active")):
			return false
	return true


func _process(_delta: float) -> void:
	var k := intensity(Time.get_ticks_msec() / 1000.0, phase) if active() else 0.0
	if k != level:
		level = k
		queue_redraw()


func _draw() -> void:
	if level <= 0.0:
		return
	# Px da viewport (sem o zoom da câmera): 1 px de braço não some no arredondamento.
	var sc := get_global_transform_with_canvas().get_scale() if is_inside_tree() else Vector2.ONE
	draw_set_transform(LIFT, 0.0, Vector2(1.0 / maxf(sc.x, 0.01), 1.0 / maxf(sc.y, 0.01)))
	for r in star_rects(level):
		var c := COLOR
		c.a *= level * float(r[1])
		draw_rect(r[0], c)


## Retângulos (px) da estrela na intensidade k: [Rect2, alfa relativo]. Miolo 1 px e quatro
## braços de até ARM_PX (a ponta mais fraca).
static func star_rects(k: float) -> Array:
	var out: Array = [[Rect2(-0.5, -0.5, 1, 1), 1.0]]
	var arm := clampi(int(roundf(k * ARM_PX)), 1, ARM_PX)
	for i in range(1, arm + 1):
		var a := 0.55 if i == arm and arm > 1 else 1.0
		for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
			out.append([Rect2(d * i - Vector2(0.5, 0.5), Vector2.ONE), a])
	return out
