class_name CampaignWorld
extends TestRoom
## Mundo da CAMPANHA (T-052, decisão 34; v2 na T-067, decisão 37): o prólogo (deslizamento,
## estrada, estacionamento, lanchonete e motel de 2 andares) montado por dados
## (`data/mundo/prologo.json` + kit iso v2 da T-066).
## Reaproveita a sala de teste inteira (jogador, lanterna, luz, câmera iso, GameUi); muda só o
## mundo: colisão das peças sólidas no Walls (colisão, linha de visão e oclusores), desenho
## pelo IsoTiles (no lugar de Floor e IsoWalls) e luzes de cenário por tipo (data/luz.json
## "cenario"). Navegação das peças sólidas. T-085: inimigos do mapa ("inimigos") e o homem
## ferido (CampaignEnemies, em foes), com o combate por turnos da sala de teste.
## T-058/T-061: interações de "interacoes" (Interactable; efeito em Interactions) mostradas pela
## GameUi (show_dialogue/show_document; sem elas, só imprime); começa sem lanterna e sem arma
## (inventário "start_act1"); documentos lidos e lanterna entram no checkpoint (SaveState).
## T-062: fase "noite"/"dia" (set_phase: luz, chuva, neblina, luzes de cenário), abertura,
## dormir e fim do prólogo (PrologueFlow) e save em arquivo (save_game; sem save: jogo novo
## com abertura; com save: abre na fase salva). T-063: todas as interações (cama e trilha
## inclusive) vêm de "interacoes"; só se faltarem cama/trilha, entram pelos "marcos" quarto_motel
## e placa_trilha. A fala "sem_lanterna" sai no F sem lanterna ou ao entrar num prédio escuro
## (noite) sem ela; o contador de documentos já começa com o total.
## T-072 (decisões 41/42): troca de mapa. A "trilha" com "destino" escurece (PrologueFlow), salva
## (mapa novo + entrada) e recarrega a cena com o outro mapa (`pending`), que clareia na
## "entrada". O save guarda o mapa atual ("mapa") e o estado de cada mapa (world.mapas.<id>:
## interações usadas e passagens abertas); CONTINUAR abre no mapa do save. Passagens forçadas
## (T-071): open_passage refaz o mapa com os bloqueios abertos (colisão, navegação e desenho).
## Textos extras do mapa ("textos") entram nas falas/documentos das Interactions.
## T-073: eventos por marco (ForestEvents: sons, deslizamento, fim), estado em mapas.<id>.eventos.
## T-077 (decisão 44): portas para interiores (contrato no topo de world_map.gd): ao pisar na
## célula da porta (check_doors), pilha de retorno (return_stack, no save em world.pilha), fade
## curto e viagem como a da trilha; interior com fundo preto, luz própria, sem chuva/neblina.
## T-100: furtividade (agachar no Player, visão em cone no Infected) e falas do primeiro grupo
## (GroupLines, marco "grupo"; estado em mapas.<id>.grupo).
## T-105 (decisão 61): ponto "salvar" (contrato em interactions.gd): save_game(id) + confirmação.
## T-107 (K2/K3 do qa-M6), regra do save: há UM save; o arquivo e o checkpoint da morte são o
## mesmo retrato ("ponto de volta"). Grava:
## 1. no ponto "salvar" (manual, com "ponto": true): volta àquela posição;
## 2. ao trocar de mapa (automático, na entrada do mapa novo), EXCETO a viagem que sai do mapa
##    onde o último save é de ponto "salvar" (sair da igreja não o substitui: keeps_save);
## 3. ao pegar item (persist_pickup): o inventário, o baú e as marcas do mapa atual (usados e
##    abertos) entram no save na hora, sem mudar o ponto de volta (mapa, posição, vida, inimigos).
## Morrer → CONTINUAR e CONTINUAR do menu abrem no ponto de volta; se ele é de outro mapa, a cena
## recarrega nele (continue_from_checkpoint). Itens pegos nunca se perdem nem reaparecem.
## T-136 (decisões 71–73): Ato II. Save com ActEnd.FLAG e sem ACT2_FLAG: abre na igreja de manhã
## (ACT2_CELL, falas ACT2_LINES de centro_pt_BR.json) com o inventário, o baú e o mundo do Ato I e
## grava o save já com ACT2_FLAG; daí em diante CONTINUA do save. No Ato II (act = 2): textos do
## centro carregados, o colchonete do fim do Ato I some, o fim de tarde das ruas vira dia
## (ACT2_AMBIENT) e todo save leva as duas marcas (_write).
## T-137 (decisões 72–74): no Ato II o combate usa CombatData.load_act2 (faca). Interação com
## "requer": "<marca>" (ex.: a trilha saida_centro das ruas, "ato2_iniciado") só existe com a
## marca (has_flag); sem ela some do mapa. Fim do M9: usar a interação M9_RADIO (rádio da
## Ferragens) toca M9_END_LINES, marca M9_FLAG e deixa objective = OBJECTIVE_POLICE (delegacia,
## Avenida Central), os dois no save (_write); sem tela de fim, o jogo segue. De dia (luz de dia,
## não fim de tarde) os comuns andam e veem menos (slow_by_day; Infected/Perception).

const MANUAL_KEY := "ponto"
## Na viagem que não grava (keeps_save): o save que continua valendo no mapa novo.
const KEEP_KEY := "save"
## Inventário do jogador que vai para o save ao pegar item (além de player.items).
const PICKUP_PROPS := ["mag", "reserve", "has_flashlight"]

## T-136: Ato II.
const ACT2_FLAG := "ato2_iniciado"
const ACT2_MAP := "igreja"
## Manhã: no corredor da nave, junto do banco com cobertor ("dormi sentado no banco").
const ACT2_CELL := Vector2(6.5, 9.5)
const ACT2_TEXTS := "centro"
const ACT2_LINES := "igreja_manha_1+igreja_manha_2+igreja_manha_3+igreja_sair"
## Perfis de ambiente do Ato I trocados no Ato II (só de dia, de manhã; decisão 72).
const ACT2_AMBIENT := {"fim_tarde": "dia_neblina"}
## T-137: fim do M9 (rádio da Ferragens) e objetivo seguinte (gancho do M10).
const M9_FLAG := "m9_concluido"
const M9_RADIO := &"radio_ferragens"
const M9_END_LINES := "radio_achado+radio_delegacia+radio_depois+fim_centro"
const EVENT_M9_END := &"m9_end"
const OBJECTIVE_KEY := "objetivo"
const OBJECTIVE_POLICE := "delegacia"  # delegacia de Ashford, fim da Avenida Central
## Interação só com a marca (T-137): "requer" do mapa.
const REQUIRES_KEY := "requer"
## Perfil de ambiente que não conta como dia para os infectados (Ato I nas ruas).
const NOT_DAY_AMBIENTS := ["fim_tarde"]
## Partes do retrato que valem só para o mapa dele (saem ao abrir o Ato II em outro mapa).
const MAP_ONLY_KEYS := ["infected", "entrada", "chegando", "volta", "porta", "save", "ponto"]

## Pediu para dormir (cama) / seguir a trilha (T-062 liga o efeito).
signal sleep_requested
signal trail_requested
## Usou uma interação: o objeto e o resultado de Interactions.run.
signal interacted(obj: Interactable, result: Dictionary)

@export var map_path := WorldMap.DEFAULT_PATH
## Testes: não troca de cena ao viajar.
@export var change_scene := true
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
var _closing_gesture := false  # a leitura fechou e o gesto que a fechou ainda não soltou
var phase: StringName = PHASE_NIGHT
var save_path := PrologueFlow.SAVE_PATH
var flow: PrologueFlow = null
var fog: Node2D = null
## T-072: retrato com que a cena começa (save ou viagem); vazio: jogo novo.
var start_snap: Dictionary = {}
var _start_resolved := false
## Estado por mapa: id -> {"used": [ids], "opened": [bloqueios]}.
var map_states: Dictionary = {}
## Destino da trilha usada ({"destino", "entrada"}).
var trail_target: Dictionary = {}
## T-073: eventos por marco do mapa (nulo se o mapa não tem).
var events: ForestEvents = null
## T-077: pilha de retorno das portas: [{"mapa", "entrada", "pos": [x, y]}].
var return_stack: Array = []
## A porta só dispara depois de o jogador estar fora de todas (não volta ao chegar numa).
var door_armed := false
## Último ponto do jogador fora das portas (a "frente" da porta, para a pilha).
var door_front := Vector2.ZERO
## Viagem em curso é por porta: {"volta": [x, y]?} (vazio: trilha).
var door_trip: Dictionary = {}
## T-085: inimigos do mapa e encontro do ferido.
var foes: CampaignEnemies = null
## T-100: falas do primeiro grupo de infectados (nulo se o mapa não tem o marco "grupo").
var group: GroupLines = null
## T-136: ato da campanha (1 ou 2) e se esta cena abre a manhã do Ato II.
var act := 1
var act2_opening := false
## T-137: M9 concluído (rádio ouvido) e objetivo atual ("" ou OBJECTIVE_POLICE).
var m9_done := false
var objective := ""

const SCENE := "res://src/core/campanha.tscn"
## T-105: confirmação do ponto de salvar (data/i18n/ui_pt_BR.json).
const SAVE_DONE_KEY := "hud.saved"
const TEXTS_FMT := "res://data/i18n/%s_pt_BR.json"
const END := "fim"
## Viagem em andamento (retrato) para a próxima cena da campanha.
static var pending: Dictionary = {}

@onready var tiles: IsoTiles = $IsoTiles


func _ready() -> void:
	kit = IsoKit.load_file()
	if prologue:
		resolve_start()
	load_map()
	for e in map.errors:
		push_warning("Campanha: " + e)
	world_rect = map.world_rect
	$Walls.rects = map.solid_rects()
	player.position = map.spawn
	loadout = "start_act1"  # sem arma, munição nem cura (decisão 28)
	add_scene_lights()
	add_backdrop()
	add_interactables()
	add_events()
	add_foes()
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
	if ui != null and is_inside_tree():
		CrouchButton.attach(self)  # T-100: AGACHAR no toque
	add_fog()
	set_phase(StringName(map.phase) if map.phase != "" else PHASE_NIGHT)
	update_doc_counter()
	if prologue:
		start_prologue()


# --- Prólogo: fases, abertura, dormir e save (T-062) ---

## Retrato inicial: viagem pendente ou save; o mapa dele vira o map_path.
func resolve_start() -> void:
	_start_resolved = true
	start_snap = pending
	pending = {}
	if start_snap.is_empty():
		start_snap = SaveState.read_file(save_path)
	m9_done = bool(start_snap.get(M9_FLAG, false))
	objective = String(start_snap.get(OBJECTIVE_KEY, ""))
	if bool(start_snap.get(ActEnd.FLAG, false)):
		act = 2
		if not bool(start_snap.get(ACT2_FLAG, false)):
			act2_opening = true
			start_snap = act2_snapshot(start_snap)
	if start_snap.has("mapa"):
		map_path = WorldMap.path_for(String(start_snap["mapa"]))
	elif not start_snap.is_empty():
		map_path = WorldMap.DEFAULT_PATH  # save antigo (T-062): prólogo


## T-136: retrato do Ato I virado manhã do Ato II: na igreja, sem o que era só do mapa do save
## (se o save não era da igreja, a pilha das portas também zera).
static func act2_snapshot(snap: Dictionary) -> Dictionary:
	var s := snap.duplicate(true)
	if String(s.get("mapa", "")) != ACT2_MAP:
		for k in MAP_ONLY_KEYS:
			s.erase(k)
		if s.get("world") is Dictionary:
			s["world"]["pilha"] = []
	else:
		for k in MAP_ONLY_KEYS:
			if k != "infected":
				s.erase(k)
	s["mapa"] = ACT2_MAP
	return s


## Monta o mapa (com os bloqueios abertos) e junta os textos dele.
func load_map(open_ids: Array = []) -> void:
	map = WorldMap.load_file(map_path, kit, open_ids)
	if map.texts != "":
		add_texts(interactions, TEXTS_FMT % map.texts)
	if act >= 2 and map.texts != ACT2_TEXTS:
		add_texts(interactions, TEXTS_FMT % ACT2_TEXTS)  # T-136: falas da manhã e do centro


## Falas e documentos de outro arquivo de textos (mapa) nas Interactions.
static func add_texts(inter: Interactions, path: String) -> void:
	path = UiText.localized_path(path)  # T-113: idioma atual
	if not FileAccess.file_exists(path):
		push_warning("Campanha: textos ausentes: " + path)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return
	inter.lines_by_key.merge(parsed.get("falas", {}), true)
	inter.documents.merge(parsed.get("documentos", {}), true)


func map_id() -> String:
	return map.id if map else WorldMap.id_from_path(map_path)


## Sem save: abertura; com save: abre na fase salva (clareando); vindo de outro mapa: clareia
## na entrada com a fala dela.
func start_prologue() -> void:
	flow = PrologueFlow.new()
	flow.world = self
	add_child(flow)
	sleep_requested.connect(flow.start_sleep)
	trail_requested.connect(_on_trail)
	if not _start_resolved:
		resolve_start()
	var snap := start_snap
	if snap.is_empty():
		flow.start_opening()
	elif act2_opening:
		start_act2(snap)
	else:
		load_game(snap)
		var entry := String(snap.get("entrada", ""))
		var fade := PrologueFlow.DOOR_FADE_S if bool(snap.get("porta", false)) else PrologueFlow.FADE_S
		flow.start_fade_in(map.entry_line(entry) if bool(snap.get("chegando", false)) else "", fade)


## T-136: manhã do dia 28 na igreja: aplica o save do Ato I, põe o jogador junto do banco, grava
## o save com ACT2_FLAG e clareia com as falas da manhã.
func start_act2(snap: Dictionary) -> void:
	load_game(snap)
	var p := ACT2_CELL * map.cell
	if player.is_inside_tree():
		player.global_position = p
	else:
		player.position = p
	player.velocity = Vector2.ZERO
	set_phase(PHASE_DAY)
	act2_opening = false
	save_game(&"ato2")
	if flow != null:
		flow.start_fade_in(ACT2_LINES)


## Trilha usada (de dia): outro mapa ou fim provisório.
func _on_trail() -> void:
	var dest := String(trail_target.get("destino", ""))
	if dest == "" or dest == END:
		flow.start_end()
	else:
		flow.start_travel(dest, String(trail_target.get("entrada", "")))


## Viagem (PrologueFlow, no escuro): salva já no mapa novo (CONTINUAR abre lá) e recarrega a
## cena com ele. Retorna o retrato.
func travel(dest: String, entry: String) -> Dictionary:
	var keep := keeps_save()
	var snap := SaveState.capture(self, &"mapa")
	snap["mapa"] = dest
	snap["entrada"] = entry
	snap.erase("infected")  # são do mapa que fica (T-085)
	_mark(snap)  # T-137: as marcas seguem também na viagem que não grava
	if door_trip.has("volta"):
		snap["volta"] = door_trip["volta"]
	if keep:
		snap[KEEP_KEY] = checkpoint.duplicate(true)  # T-107: o save manual segue valendo
	else:
		_write(snap)
	snap["chegando"] = true
	if not door_trip.is_empty():
		snap["porta"] = true
	door_trip = {}
	pending = snap
	if change_scene and is_inside_tree():
		get_tree().change_scene_to_file.call_deferred(SCENE)
	return snap


static func has_save(path := PrologueFlow.SAVE_PATH) -> bool:
	return not SaveState.read_file(path).is_empty()


## T-107: a viagem não grava se o último save é de ponto "salvar" feito neste mapa.
func keeps_save() -> bool:
	return bool(checkpoint.get(MANUAL_KEY, false)) and String(checkpoint.get("mapa", "")) == map_id()


## Save manual (dormir; T-105 ponto "salvar", point = true): retrato da sala no arquivo e como
## checkpoint.
func save_game(id: StringName = &"cama", point := false) -> bool:
	checkpoint = SaveState.capture(self, id)
	checkpoint["mapa"] = map_id()
	if point:
		checkpoint[MANUAL_KEY] = true
	return _write(checkpoint)


## Grava o retrato no arquivo do save; no Ato II, com as marcas dos atos (T-136).
func _write(snap: Dictionary) -> bool:
	_mark(snap)
	return SaveState.write_file(save_path, snap)


## Marcas dos atos (T-136), do M9 e o objetivo (T-137) no retrato.
func _mark(snap: Dictionary) -> void:
	if act >= 2:
		snap[ActEnd.FLAG] = true
		snap[ACT2_FLAG] = true
	if m9_done:
		snap[M9_FLAG] = true
	if objective != "":
		snap[OBJECTIVE_KEY] = objective


## T-137: a marca vale agora? (ato1_concluido/ato2_iniciado: Ato II; m9_concluido: rádio ouvido).
func has_flag(flag: String) -> bool:
	if flag == "":
		return true
	if flag == ActEnd.FLAG or flag == ACT2_FLAG:
		return act >= 2
	return flag == M9_FLAG and m9_done


## T-107 (K3): item pego vai para o save na hora (arquivo e checkpoint): inventário, baú,
## documentos lidos e as marcas do mapa atual. O ponto de volta não muda. Sem save, nada.
func persist_pickup() -> bool:
	if checkpoint.is_empty():
		return false
	var now := SaveState.capture(self)
	var pl: Dictionary = checkpoint.get("player", {})
	for k in PICKUP_PROPS:
		if now["player"].has(k):
			pl[k] = now["player"][k]
	pl["items"] = now["player"]["items"]
	checkpoint["player"] = pl
	var nw: Dictionary = now.get("world", {})
	var w: Dictionary = checkpoint.get("world", {})
	for k in ["docs_read", "bau"]:
		if nw.has(k):
			w[k] = nw[k]
	var cur := map_id()
	var ms: Dictionary = (nw.get("mapas", {}) as Dictionary).get(cur, {})
	var maps: Dictionary = w.get("mapas", {})
	var saved: Dictionary = maps.get(cur, {})
	saved["used"] = ms.get("used", [])
	saved["opened"] = ms.get("opened", [])
	maps[cur] = saved
	w["mapas"] = maps
	if String(checkpoint.get("mapa", cur)) == cur:
		w["used"] = saved["used"].duplicate()
		w["opened"] = saved["opened"].duplicate()
	checkpoint["world"] = w
	return _write(checkpoint)


## Morreu → CONTINUAR (T-107): ponto de volta de outro mapa (save na igreja, morte na rua) recarrega
## a cena nele; do mesmo mapa, como na sala de teste.
func continue_from_checkpoint() -> bool:
	if not has_checkpoint() or String(checkpoint.get("mapa", map_id())) == map_id():
		return super()
	turn.abort()
	set_frozen(false)
	pending = checkpoint.duplicate(true)
	_mark(pending)
	if change_scene and is_inside_tree():
		get_tree().change_scene_to_file.call_deferred(SCENE)
	return true


## Aplica o retrato; com "entrada" (veio de outro mapa), o jogador fica nela.
func load_game(snap: Dictionary) -> void:
	SaveState.apply(self, snap)
	checkpoint = snap.duplicate(true)
	if snap.has("entrada"):
		var entry := String(snap["entrada"])
		var p := map.entry_point(entry)
		if not map.entries.has(entry) and snap.has("volta"):
			p = SaveState.to_vec(snap["volta"])  # T-077: frente da porta de onde saiu
		if player.is_inside_tree():
			player.global_position = p
		else:
			player.position = p
		if map.entry_dir(entry) >= 0:
			player.dir8 = map.entry_dir(entry)
		for k in ["entrada", "chegando", "volta", "porta"]:
			checkpoint.erase(k)
		checkpoint["player"]["pos"] = SaveState.vec(p)
	if not snap.has("infected"):
		checkpoint["infected"] = SaveState.capture(self)["infected"]  # os deste mapa (T-085)
	if snap.get(KEEP_KEY) is Dictionary:
		checkpoint = (snap[KEEP_KEY] as Dictionary).duplicate(true)  # T-107: vale o save manual


## Noite: chuva, ambiente escuro, luzes de cenário. Dia: neblina, ambiente "dia_neblina",
## cenário apagado e lanterna desligada ao virar (continua com ela).
func set_phase(p: StringName) -> void:
	var was_night := night
	phase = PHASE_DAY if p == PHASE_DAY else PHASE_NIGHT
	night = phase == PHASE_NIGHT
	interactions.night = night
	var cm := get_node_or_null(^"CanvasModulate") as CanvasModulate
	if cm:
		cm.color = LightConfig.ambient_profile(LightConfig.get_default(), ambient_name())
	var inside := map != null and map.interior
	var rain := get_node_or_null(^"ScreenFx/Rain")
	if rain:
		rain.visible = night and not inside
		rain.set_process(night and not inside)
	if fog:
		fog.visible = not night and not inside
		fog.set_process(not night and not inside)
	if tiles != null:
		tiles.set_phase(String(phase))  # T-079: janelas com a luz de fora da fase
	for c in get_children():
		if c is SceneLamp:
			c.visible = night
			c.enabled = night
			c.set_process(night)
	if was_night and not night and player:
		player.set_flashlight(false)


## T-137 (roteiro 2.4, decisão 72): dia de verdade (não o fim de tarde do Ato I): comuns mais
## lentos e menos atentos.
func slow_by_day() -> bool:
	return not night and not NOT_DAY_AMBIENTS.has(ambient_name())


## T-137: Ato II com os números da faca (combate_ato2.json por cima do Ato I).
func combat_data() -> Dictionary:
	return CombatData.load_act2() if act >= 2 else CombatData.load_default()


## Perfil de ambiente da fase: o do mapa ("luz", T-077) ou o padrão.
func ambient_name() -> String:
	var def := String(PHASE_AMBIENT[phase])
	var prof := String(map.light_profiles.get(String(phase), def)) if map != null else def
	if act >= 2:
		prof = String(ACT2_AMBIENT.get(prof, prof))  # T-136: Ato II de manhã
	return prof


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
		if act >= 2 and is_act1_end(d):
			continue  # T-136: o colchonete do fim do Ato I não volta
		if not has_flag(String(d.get(REQUIRES_KEY, ""))):
			continue  # T-137: ex. saída para o centro só no Ato II
		var it := Interactable.from_dict(d, map.cell)
		it.room = self
		holder.add_child(it)


## Trilha do fim do Ato I (destino "fim").
static func is_act1_end(d: Dictionary) -> bool:
	return String(d.get("tipo", "")) == "trilha" and String(d.get("destino", "")) == END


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


## Lendo diálogo/documento: trava o jogador e o USAR. Segue "lendo" até soltar o toque/clique/tecla
## que fechou a leitura (T-092, J5 do qa-M5): o resto desse gesto não chega à luta nem a outra ação.
func is_reading() -> bool:
	if ui != null and ui.has_method(&"is_reading") and ui.is_reading():
		_closing_gesture = true
		return true
	if _closing_gesture and not closing_gesture_held():
		_closing_gesture = false
	return _closing_gesture


## Botão/tecla que fecha a leitura ainda apertado (o toque conta como clique emulado).
static func closing_gesture_held() -> bool:
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_action_pressed(&"interact") \
		or Input.is_action_pressed(&"ui_accept")


func _process(delta: float) -> void:
	player.locked = is_reading() or (flow != null and flow.locks_player()) or (events != null and events.locks_player())
	if foes != null:
		foes.tick(delta)
	if group != null:
		group.tick()
	check_dark()
	check_doors()


# --- Portas e interiores (T-077) ---

## Pisou na célula de uma porta armada (livre, sem fala nem fade): usa. Fora delas, arma e
## guarda a frente.
func check_doors() -> bool:
	if map == null or player == null or map.doors.is_empty():
		return false
	var pos := player.global_position if player.is_inside_tree() else player.position
	var d := map.door_at(pos)
	if d.is_empty():
		door_armed = true
		door_front = pos
		return false
	if not door_armed or is_reading() or not door_trip.is_empty():
		return false
	if (flow != null and not flow.is_idle()) or (events != null and events.locks_player()):
		return false
	return not use_door(d).is_empty()


## Atravessa a porta: acerta a pilha e viaja (fade curto). Retorna {"destino", "entrada"}
## (vazio: "voltar" sem pilha, não faz nada).
func use_door(d: Dictionary) -> Dictionary:
	door_armed = false
	var dest := String(d.get("destino", ""))
	var entry := String(d.get("entrada", ""))
	var back: Dictionary = {}
	if dest == WorldMap.BACK:
		if return_stack.is_empty():
			return {}
		back = return_stack.pop_back()
		dest = String(back.get("mapa", ""))
		entry = String(back.get("entrada", ""))
	elif not return_stack.is_empty() and String(return_stack[-1].get("mapa", "")) == dest:
		back = return_stack.pop_back()
		if entry == "":
			entry = String(back.get("entrada", ""))
	else:
		var ret := String(d.get("retorno", ""))
		return_stack.append({"mapa": map_id(), "entrada": ret if ret != "" else String(d.get("id", "")),
				"pos": SaveState.vec(door_front)})
	if dest == "":
		return {}
	door_trip = {"volta": back["pos"]} if back.has("pos") else {"porta": true}
	Audio.play("porta_abrir")  # T-110
	if flow != null:
		flow.start_travel(dest, entry, PrologueFlow.DOOR_FADE_S)
	else:
		travel(dest, entry)
	return {"destino": dest, "entrada": entry}


## Interior: fundo preto em volta do mapa (abaixo do chão).
func add_backdrop() -> void:
	if map == null or not map.interior or has_node(^"Backdrop"):
		return
	var b := Backdrop.new()
	b.name = "Backdrop"
	b.area = map.world_rect.grow(4096.0)
	add_child(b)


class Backdrop extends Node2D:
	var area := Rect2()

	func _ready() -> void:
		z_as_relative = false
		z_index = IsoMath.FLOOR_Z - 1

	func _draw() -> void:
		draw_rect(area, Color.BLACK)


## Noite, sem lanterna e dentro de um prédio (sem energia): fala "sem_lanterna" (uma vez,
## como no F). Não fala por cima de outra fala nem durante abertura/fade.
func check_dark() -> bool:
	if not in_dark() or interactions.no_light_said or is_reading():
		return false
	if flow != null and not flow.is_idle():
		return false
	_on_flashlight_missing()
	return true


## T-079: com os prédios fechados por fora ("telhado_some": false), só o interior conta (a célula
## da porta fica dentro da área do prédio e não deve falar antes de trocar de mapa).
func in_dark() -> bool:
	return night and player != null and not player.has_flashlight and map != null \
		and (map.interior or (map.roof_hides and map.building_at(player.position) != ""))


## Alvo da dica "E USAR" (PC): o do USAR; nulo no toque ou lendo.
func hint_target() -> Node2D:
	if ui != null and bool(ui.get(&"touch_mode")):
		return null
	return interactable_near()


## Interactable.interact chama: aplica o efeito e manda os textos para a interface.
func run_interaction(obj: Interactable) -> Dictionary:
	var fresh := obj.kind == &"item" and not obj.used
	var r := interactions.run(obj, player)
	if obj.id == M9_RADIO and not m9_done:
		finish_m9(r)
	elif fresh and obj.used:
		persist_pickup()  # T-107 (K3)
	if r.event == Interactions.EVENT_SAVE:
		_save_here(obj, r)
	var sound := MatchAudio.interaction_sound(obj.kind, fresh and obj.used, r, obj.line_key)
	if sound != "":
		Audio.play(sound, MatchAudio.pos_of(obj))  # T-110
	if r.document != &"":
		_show_document(r.document)
	if not (r.lines as Array).is_empty():
		_show_dialogue(r.lines)
	interacted.emit(obj, r)
	if r.event == &"sleep":
		sleep_requested.emit()
	elif r.event == &"trail":
		var d := interaction_data(obj.id)
		trail_target = {"destino": String(d.get("destino", "")), "entrada": String(d.get("entrada", ""))}
		trail_requested.emit()
	return r


## T-137: fim do M9 (rádio da Ferragens): falas do rádio e de fim_centro, marca no save e
## objetivo na delegacia. Sem tela de fim: o jogo continua.
func finish_m9(r: Dictionary) -> void:
	m9_done = true
	objective = OBJECTIVE_POLICE
	var l := interactions.lines(M9_END_LINES)
	if not l.is_empty():
		r.lines = l
	r.event = EVENT_M9_END
	persist_pickup()  # o rádio usado, a marca e o objetivo vão para o save (sem mudar o ponto de volta)


## T-105: ponto "salvar": fora de luta e vivo, grava save + checkpoint e junta a confirmação
## (SAVE_DONE_KEY) às falas; senão nada acontece (sem falas nem evento).
func _save_here(obj: Interactable, r: Dictionary) -> void:
	var empty: Array[String] = []
	if (turn != null and turn.active) or player.hp <= 0 or not save_game(obj.id, true):
		r.event = &""
		r.lines = empty
		return
	(r.lines as Array).append(UiText.t(SAVE_DONE_KEY))


func _on_flashlight_missing() -> void:
	var l := interactions.no_flashlight()
	if not l.is_empty():
		_show_dialogue(l)


func _show_dialogue(lines: Array[String]) -> void:
	if ui != null and ui.has_method(&"show_dialogue"):
		ui.show_dialogue(lines)
	else:
		print("[fala] ", " / ".join(lines))


## Contador "DOCUMENTOS n/total" da interface (T-086: total = documentos da campanha inteira).
func update_doc_counter() -> void:
	if ui != null and ui.has_method(&"set_documents_read"):
		ui.set_documents_read(interactions.docs_read.size(), maxi(interactions.documents_total(), documents_total()))


static var _docs_total := -1


## T-086: documentos da campanha: os do prólogo e os dos textos de todos os mapas
## (data/mundo/*.json "textos"), sem repetir id. Calculado uma vez.
static func documents_total() -> int:
	if _docs_total >= 0:
		return _docs_total
	var files: Array[String] = [Interactions.TEXTS_PATH]
	for f in DirAccess.get_files_at(WorldMap.DIR):
		if f.get_extension() != "json":
			continue
		var m: Variant = JSON.parse_string(FileAccess.get_file_as_string(WorldMap.DIR + f))
		if m is Dictionary and String(m.get("textos", "")) != "":
			var t := TEXTS_FMT % String(m["textos"])
			if not files.has(t):
				files.append(t)
	var ids := {}
	for t in files:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(t)) if FileAccess.file_exists(t) else null
		if parsed is Dictionary and parsed.get("documentos") is Dictionary:
			for k in parsed["documentos"]:
				ids[String(k)] = true
	_docs_total = ids.size()
	return _docs_total


func _show_document(id: StringName) -> void:
	update_doc_counter()
	if ui != null and ui.has_method(&"show_document"):
		ui.show_document(id, interactions.documents.get(String(id), {}))
	else:
		print("[documento] ", id)


## Item de "interacoes" do mapa pelo id (vazio se não há).
func interaction_data(id: StringName) -> Dictionary:
	if map:
		for d in map.interactions:
			if String(d.get("id", "")) == String(id):
				return d
	return {}


## Estado do mundo para o checkpoint (SaveState): documentos lidos, fala sem lanterna, fase e,
## por mapa (T-072), interações usadas e passagens abertas ("used"/"opened" do mapa atual
## também no topo).
func world_state() -> Dictionary:
	var s := interactions.state()
	var used: Array = []
	for it in interactable_list():
		if it.used:
			used.append(String(it.id))
	s["used"] = used
	s["fase"] = String(phase)
	map_states[map_id()] = {"used": used.duplicate(), "opened": (s.get("opened", []) as Array).duplicate()}
	if events != null:
		map_states[map_id()]["eventos"] = events.state()
	if foes != null:
		map_states[map_id()]["inimigos"] = foes.state()
	if group != null:
		map_states[map_id()]["grupo"] = group.state()
	s["mapas"] = map_states.duplicate(true)
	s["pilha"] = return_stack.duplicate(true)
	return s


func apply_world_state(s: Dictionary) -> void:
	var st := s.duplicate(true)
	if s.get("pilha") is Array:
		return_stack = s["pilha"].duplicate(true)
	if s.get("mapas") is Dictionary:
		map_states = s["mapas"].duplicate(true)
		var ms: Dictionary = map_states.get(map_id(), {})
		st["used"] = ms.get("used", [])
		st["opened"] = ms.get("opened", [])
	interactions.apply_state(st)
	var used: Array = st.get("used", [])
	for it in interactable_list():
		it.used = used.has(String(it.id))
	refresh_map()
	if events != null:
		events.apply_state(map_states.get(map_id(), {}).get("eventos", []))
	if foes != null:
		foes.apply_state(map_states.get(map_id(), {}).get("inimigos", {}))
	if group != null:
		group.apply_state(map_states.get(map_id(), {}).get("grupo", {}))
	if map != null and map.phase != "":
		set_phase(StringName(map.phase))
	elif s.has("fase"):
		set_phase(StringName(String(s["fase"])))
	update_doc_counter()


## Interactions.force chama ao forçar: o bloqueio sai do mapa.
func open_passage(_id: StringName) -> void:
	refresh_map()


static func _names(a: Array) -> Array[String]:
	var out: Array[String] = []
	for v in a:
		out.append(String(v))
	out.sort()
	return out


## Remonta o mapa se as passagens abertas mudaram: colisão, navegação e desenho.
func refresh_map() -> void:
	if map == null or kit == null or _names(map.opened) == _names(interactions.opened):
		return
	map = WorldMap.load_file(map_path, kit, interactions.opened)
	if events != null:
		events.decorate(map)
	apply_map_view()


## Colisão, navegação e desenho do mapa atual (refresh_map e o soterramento da T-073).
func apply_map_view() -> void:
	if has_node(^"Walls"):
		$Walls.rects = map.solid_rects()
		if nav != null:
			build_nav()
	if tiles != null and tiles.map != null:
		tiles.setup(map, kit, player)


## T-085: inimigos de "inimigos" do mapa (em $Actors) e o encontro do ferido.
func add_foes() -> void:
	if foes != null:
		return
	foes = CampaignEnemies.new()
	foes.name = "Foes"
	foes.cell = map.cell
	add_child(foes)
	foes.bind(self)
	var list := CampaignEnemies.read_list(map_path)
	foes.spawn(list, $Actors)
	group = GroupLines.from_map(map, list)
	if group != null:
		group.name = "GroupLines"
		group.world = self
		add_child(group)


## T-073: eventos por marco (só se o mapa tem gatilhos).
func add_events() -> void:
	if events != null or ForestEvents.triggers_for(map).is_empty():
		return
	events = ForestEvents.new()
	events.world = self
	add_child(events)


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
	tiles.phase = String(phase)
	tiles.setup(map, kit, player)
