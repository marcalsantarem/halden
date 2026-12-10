class_name CampaignWorld
extends TestRoom
## Mundo da CAMPANHA (T-052, decisão 34; v2 na T-067, decisão 37): o prólogo (deslizamento,
## estrada, estacionamento, lanchonete e motel de 2 andares) montado por dados
## (`data/mundo/prologo.json` + kit iso v2 da T-066).
## Reaproveita a sala de teste inteira (jogador, lanterna, luz, câmera iso, GameUi); muda só o
## mundo: colisão das peças sólidas no Walls (colisão, linha de visão e oclusores), desenho
## pelo IsoTiles (no lugar de Floor e IsoWalls) e luzes de cenário por tipo (data/luz.json
## "cenario"). Sem combate nem infectados por enquanto; a navegação já sai das peças sólidas.
## T-058/T-061: interações de "interacoes" (Interactable; efeito em Interactions) mostradas pela
## GameUi (show_dialogue/show_document; sem elas, só imprime); começa sem lanterna e sem arma
## (inventário "start_act1"); documentos lidos e lanterna entram no checkpoint (SaveState).
## T-062: fase "noite"/"dia" (set_phase: luz, chuva, neblina, luzes de cenário), abertura,
## dormir e fim do prólogo (PrologueFlow) e save em arquivo (save_game; sem save: jogo novo
## com abertura; com save: abre na fase salva). T-063: todas as interações (cama e trilha
## inclusive) vêm de "interacoes"; só se faltarem cama/trilha, entram pelos "marcos" quarto_motel
## e placa_trilha. A fala "sem_lanterna" sai no F sem lanterna ou ao entrar num prédio escuro
## (noite) sem ela; o contador de documentos já começa com o total.

## Pediu para dormir (cama) / seguir a trilha (T-062 liga o efeito).
signal sleep_requested
signal trail_requested
## Usou uma interação: o objeto e o resultado de Interactions.run.
signal interacted(obj: Interactable, result: Dictionary)

@export var map_path := WorldMap.DEFAULT_PATH
## Liga abertura/dormir/fim (PrologueFlow) e o save em arquivo.
@export var prologue := true

const PHASE_NIGHT := &"noite"
const PHASE_DAY := &"dia"
## Perfil de ambiente (data/luz.json "ambiente") de cada fase.
const PHASE_AMBIENT := {&"noite": "noite", &"dia": "dia_neblina"}
## Interações que faltarem no mapa: tipo -> [id, marco, fala, extra].
const FALLBACK_INTERACTIONS := [
	{"id": "cama", "tipo": "cama", "marco": "quarto_motel", "fala": "cama", "so_noite": true},
	{"id": "trilha", "tipo": "trilha", "marco": "placa_trilha", "fala": "placa_trilha"},
]

var map: WorldMap = null
var kit: IsoKit = null
var interactions := Interactions.load_file()
## Interface com a caixa de diálogo/documento (a GameUi irmã); nula em teste.
var ui: Node = null
var phase: StringName = PHASE_NIGHT
var save_path := PrologueFlow.SAVE_PATH
var flow: PrologueFlow = null
var fog: Node2D = null

@onready var tiles: IsoTiles = $IsoTiles


func _ready() -> void:
	kit = IsoKit.load_file()
	map = WorldMap.load_file(map_path, kit)
	for e in map.errors:
		push_warning("Campanha: " + e)
	world_rect = map.world_rect
	$Walls.rects = map.solid_rects()
	player.position = map.spawn
	loadout = "start_act1"  # sem arma, munição nem cura (decisão 28)
	add_scene_lights()
	add_interactables()
	super._ready()
	start_without_items(player)
	player.flashlight_missing.connect(_on_flashlight_missing)
	var layer := CanvasLayer.new()
	layer.name = "InteractHint"
	layer.layer = 5
	var hint := preload("res://src/match/interact_hint.gd").new()
	hint.room = self
	layer.add_child(hint)
	add_child(layer)
	if ui == null and get_parent():
		ui = get_parent().get_node_or_null(^"GameUi")
	add_fog()
	set_phase(PHASE_NIGHT)
	update_doc_counter()
	if prologue:
		start_prologue()


# --- Prólogo: fases, abertura, dormir e save (T-062) ---

## Sem save: abertura; com save: abre na fase salva (clareando).
func start_prologue() -> void:
	flow = PrologueFlow.new()
	flow.world = self
	add_child(flow)
	sleep_requested.connect(flow.start_sleep)
	trail_requested.connect(flow.start_end)
	var snap := SaveState.read_file(save_path)
	if snap.is_empty():
		flow.start_opening()
	else:
		load_game(snap)
		flow.start_fade_in()


static func has_save(path := PrologueFlow.SAVE_PATH) -> bool:
	return not SaveState.read_file(path).is_empty()


## Save manual (dormir): retrato da sala no arquivo e como checkpoint.
func save_game() -> bool:
	checkpoint = SaveState.capture(self, &"cama")
	return SaveState.write_file(save_path, checkpoint)


func load_game(snap: Dictionary) -> void:
	SaveState.apply(self, snap)
	checkpoint = snap.duplicate(true)


## Noite: chuva, ambiente escuro, luzes de cenário. Dia: neblina, ambiente "dia_neblina",
## cenário apagado e lanterna desligada ao virar (continua com ela).
func set_phase(p: StringName) -> void:
	var was_night := night
	phase = PHASE_DAY if p == PHASE_DAY else PHASE_NIGHT
	night = phase == PHASE_NIGHT
	interactions.night = night
	var cm := get_node_or_null(^"CanvasModulate") as CanvasModulate
	if cm:
		cm.color = LightConfig.ambient_profile(LightConfig.get_default(), PHASE_AMBIENT[phase])
	var rain := get_node_or_null(^"ScreenFx/Rain")
	if rain:
		rain.visible = night
		rain.set_process(night)
	if fog:
		fog.visible = not night
		fog.set_process(not night)
	for c in get_children():
		if c is SceneLamp:
			c.visible = night
			c.enabled = night
			c.set_process(night)
	if was_night and not night and player:
		player.set_flashlight(false)


func add_fog() -> void:
	var fx := get_node_or_null(^"ScreenFx")
	if fx == null or fog != null:
		return
	fog = Fog.new()
	fog.name = "Fog"
	fx.add_child(fog)


func show_line(key: String) -> void:
	var l := interactions.lines(key)
	if not l.is_empty():
		_show_dialogue(l)


# --- Interação (T-058/T-061) ---

## Começo do prólogo: sem lanterna (está no porta-luvas); arma e munição já vêm vazias do
## inventário "start_act1".
static func start_without_items(p: Player) -> void:
	p.has_flashlight = false
	p.set_flashlight(false)


## Um Interactable por item de "interacoes" do mapa (nó Interactables).
func add_interactables() -> void:
	var holder := Node2D.new()
	holder.name = "Interactables"
	add_child(holder)
	for d in map.interactions + missing_interactions(map):
		var it := Interactable.from_dict(d, map.cell)
		it.room = self
		holder.add_child(it)


## Cama e trilha que o mapa não traz, nos marcos (T-062).
static func missing_interactions(m: WorldMap) -> Array:
	var kinds := {}
	for d in m.interactions:
		kinds[String(d.get("tipo", ""))] = true
	var out: Array = []
	for f: Dictionary in FALLBACK_INTERACTIONS:
		if kinds.has(f["tipo"]) or not m.marks.has(f["marco"]):
			continue
		var c: Vector2i = m.marks[f["marco"]]
		var d := f.duplicate()
		d.erase("marco")
		d["celula"] = [c.x, c.y]
		out.append(d)
	return out


func interactable_list() -> Array:
	var holder := get_node_or_null(^"Interactables")
	return holder.get_children() if holder else []


## Lendo diálogo/documento: trava o jogador e o USAR.
func is_reading() -> bool:
	return ui != null and ui.has_method(&"is_reading") and ui.is_reading()


func _process(_delta: float) -> void:
	player.locked = is_reading() or (flow != null and flow.locks_player())
	check_dark()


## Noite, sem lanterna e dentro de um prédio (sem energia): fala "sem_lanterna" (uma vez,
## como no F). Não fala por cima de outra fala nem durante abertura/fade.
func check_dark() -> bool:
	if not in_dark() or interactions.no_light_said or is_reading():
		return false
	if flow != null and not flow.is_idle():
		return false
	_on_flashlight_missing()
	return true


func in_dark() -> bool:
	return night and player != null and not player.has_flashlight and map != null \
		and map.building_at(player.position) != ""


## Alvo da dica "E USAR" (PC): o do USAR; nulo no toque ou lendo.
func hint_target() -> Node2D:
	if ui != null and bool(ui.get(&"touch_mode")):
		return null
	return interactable_near()


## Interactable.interact chama: aplica o efeito e manda os textos para a interface.
func run_interaction(obj: Interactable) -> Dictionary:
	var r := interactions.run(obj, player)
	if r.document != &"":
		_show_document(r.document)
	if not (r.lines as Array).is_empty():
		_show_dialogue(r.lines)
	interacted.emit(obj, r)
	if r.event == &"sleep":
		sleep_requested.emit()
	elif r.event == &"trail":
		trail_requested.emit()
	return r


func _on_flashlight_missing() -> void:
	var l := interactions.no_flashlight()
	if not l.is_empty():
		_show_dialogue(l)


func _show_dialogue(lines: Array[String]) -> void:
	if ui != null and ui.has_method(&"show_dialogue"):
		ui.show_dialogue(lines)
	else:
		print("[fala] ", " / ".join(lines))


## Contador "DOCUMENTOS n/total" da interface (total = documentos de prologo_pt_BR.json).
func update_doc_counter() -> void:
	if ui != null and ui.has_method(&"set_documents_read"):
		ui.set_documents_read(interactions.docs_read.size(), interactions.documents_total())


func _show_document(id: StringName) -> void:
	update_doc_counter()
	if ui != null and ui.has_method(&"show_document"):
		ui.show_document(id)
	else:
		print("[documento] ", id)


## Estado do mundo para o checkpoint (SaveState): documentos lidos, fala sem lanterna e
## interações usadas.
func world_state() -> Dictionary:
	var s := interactions.state()
	var used: Array = []
	for it in interactable_list():
		if it.used:
			used.append(String(it.id))
	s["used"] = used
	s["fase"] = String(phase)
	return s


func apply_world_state(s: Dictionary) -> void:
	interactions.apply_state(s)
	var used: Array = s.get("used", [])
	for it in interactable_list():
		it.used = used.has(String(it.id))
	if s.has("fase"):
		set_phase(StringName(String(s["fase"])))
	update_doc_counter()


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
