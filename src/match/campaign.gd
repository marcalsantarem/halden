class_name CampaignWorld
extends TestRoom
## Mundo da CAMPANHA (T-052, decisão 34; v2 na T-067, decisão 37): o prólogo (deslizamento,
## estrada, estacionamento, lanchonete e motel de 2 andares) montado por dados
## (`data/mundo/prologo.json` + kit iso v2 da T-066).
## Reaproveita a sala de teste inteira (jogador, lanterna, luz, câmera iso, GameUi); muda só o
## mundo: colisão das peças sólidas no Walls (colisão, linha de visão e oclusores), desenho
## pelo IsoTiles (no lugar de Floor e IsoWalls) e luzes de cenário por tipo (data/luz.json
## "cenario"). Sem combate nem infectados por enquanto; a navegação já sai das peças sólidas.

@export var map_path := WorldMap.DEFAULT_PATH

var map: WorldMap = null
var kit: IsoKit = null

@onready var tiles: IsoTiles = $IsoTiles


func _ready() -> void:
	kit = IsoKit.load_file()
	map = WorldMap.load_file(map_path, kit)
	for e in map.errors:
		push_warning("Campanha: " + e)
	world_rect = map.world_rect
	$Walls.rects = map.solid_rects()
	player.position = map.spawn
	add_scene_lights()
	super._ready()


## Luzes de cenário do mapa, com os valores do tipo em data/luz.json "cenario".
func add_scene_lights() -> void:
	var types: Dictionary = LightConfig.get_default().get("cenario", {})
	var i := 0
	for l in map.lights:
		var cfg: Dictionary = types.get(l["tipo"], {})
		var lamp := SceneLamp.new()
		lamp.name = "Luz_%s_%d" % [l["tipo"], i]
		lamp.position = l["pos"]
		lamp.color = LightConfig.color(cfg.get("cor", [1, 1, 1]))
		lamp.radius = float(cfg.get("raio_px", 90))
		lamp.base_energy = float(cfg.get("energia", 0.9))
		lamp.flicker = bool(cfg.get("pisca", false))
		lamp.fixture = bool(cfg.get("luminaria", true))
		add_child(lamp)
		i += 1


## Grade de navegação do mundo inteiro, marcando só as células cobertas por cada bloco
## (a NavGrid.build testa cada célula contra todos os blocos: lento num mapa grande).
## Pontos nos múltiplos de 8 px: o meio das portas (1 célula de 16 px) cai num ponto e a
## grade passa por elas.
func build_nav() -> void:
	nav = build_fast_nav(world_rect, $Walls.rects, Infected.RADIUS + NAV_MARGIN_PX)


static func build_fast_nav(area: Rect2, rects: Array, clearance: float) -> NavGrid:
	var n := NavGrid.new()
	n.area = area
	n.clearance = clearance
	var cs := NavGrid.CELL
	var g := n.grid
	g.region = Rect2i(0, 0, int(ceil(area.size.x / cs)) + 1, int(ceil(area.size.y / cs)) + 1)
	g.cell_size = Vector2(cs, cs)
	g.offset = area.position
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	for r: Rect2 in rects:
		var b := r.grow(clearance)
		n._blocks.append(b)
		# Centros de célula dentro de b (mesmo critério de NavGrid._blocked).
		var x0 := maxi(0, int(ceil((b.position.x - area.position.x) / cs)))
		var y0 := maxi(0, int(ceil((b.position.y - area.position.y) / cs)))
		var x1 := mini(g.region.size.x - 1, int(floor((b.end.x - area.position.x) / cs)))
		var y1 := mini(g.region.size.y - 1, int(floor((b.end.y - area.position.y) / cs)))
		for x in range(x0, x1 + 1):
			for y in range(y0, y1 + 1):
				if b.has_point(g.get_point_position(Vector2i(x, y))):
					g.set_point_solid(Vector2i(x, y))
	return n


func setup_view() -> void:
	super.setup_view()
	tiles.setup(map, kit, player)
