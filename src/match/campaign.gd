class_name CampaignWorld
extends TestRoom
## Mundo da CAMPANHA (T-052, decisão 34): o prólogo (estrada, estacionamento, lanchonete e motel)
## montado por dados (`data/mundo/prologo.json` + kit iso da T-051) para testar mundo e arte.
## Reaproveita a sala de teste inteira (jogador, lanterna, luz, câmera iso, GameUi); muda só o
## mundo: colisão das peças sólidas no Walls (colisão, linha de visão e oclusores), desenho
## pelo IsoTiles (no lugar de Floor e IsoWalls) e luzes de cenário por tipo (data/luz.json
## "cenario"). Sem combate nem infectados por enquanto (sem navegação).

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


## Sem infectados: sem grade de navegação (montar a do mundo inteiro custa no celular).
func build_nav() -> void:
	nav = null


func setup_view() -> void:
	super.setup_view()
	tiles.setup(map, kit, player)
