class_name CampaignEnemies
extends Node
## Inimigos dos mapas da CAMPANHA (T-085, decisão 50). Contrato do mapa (AG07):
## "inimigos": [{"id", "tipo": "ferido" | "comum" | "corredor", "celula": [x, y], "dir"}]; o nó
## do infectado tem o nome = id (chave no retrato do SaveState).
## Homem ferido (estágio 1): sentado; a SEE_CELLS fala "ferido_ver"; a TALK_CELLS (ou USAR nele)
## "ferido_1", "ferido_2", levanta ("levantar") com "ferido_ataque" e abre o combate por turnos
## (emboscada: ele ataca primeiro), sem opção de acalmar. Vencer: "luta_vitoria". Fugir: o estado
## "fuga" vale na hora (a loja é pequena: T-091, QA J2) e "luta_fuga" sai quando ele não persegue
## e o jogador está a mais de FLED_CELLS dele (ou fora da vista). Sair pela porta no meio da luta
## também conta como fuga. Estado por mapa (world.mapas.<id>.inimigos):
## id -> "morto" (não volta) ou "fuga" (volta já em pé, sem a conversa).
##
## T-099 comum (decisão 56): {"id", "tipo": "comum", "celula", "dir"?, "estado"?: "vagando" |
## "parado", "raio"?: células de vagar (padrão do Infected)}. "dir" é para onde olha (vale também
## para quem fica "parado"); o estado é o de repouso (volta a ele ao restaurar e ao desistir). Entra
## no combate por turnos da sala (pistola, empurrão, pé de cabra; agarrão do comum). Qualquer
## inimigo do mapa derrubado (o nó sumiu ou vida 0) vai como "morto" no save do mapa, em qualquer
## luta; ferido e comum mortos não voltam.
## T-100: os inimigos do mapa veem em cone (Infected.sight_cone): furtividade na campanha.
##
## world: CampaignWorld (ou dublê) com player, turn, show_line(key), is_reading(), has_los(a, b)
## e infected_list().

const SEE_CELLS := 3.0
const TALK_CELLS := 1.5
## Distância (células) para a fala de fuga, com ele sem perseguir.
const FLED_CELLS := 3.0
## Tipo do mapa -> kind do Infected.
const TYPES := {"ferido": &"ferido", "comum": &"common", "corredor": &"runner"}
const DEAD := "morto"
## "estado" do mapa -> estado de repouso do Infected.
const REST_STATES := {"vagando": Infected.State.WANDER, "parado": Infected.State.IDLE}
const FLED := "fuga"
const LINE_SEE := "ferido_ver"
const LINE_TALK := ["ferido_1", "ferido_2"]
const LINE_ATTACK := "ferido_ataque"
const LINE_WIN := "luta_vitoria"
const LINE_FLED := "luta_fuga"

var world: Node = null
var cell := 16.0
## id -> DEAD / FLED (o que fica no save do mapa).
var states: Dictionary = {}
var _seen := {}  # ids que já tocaram ferido_ver
var _talk: Infected = null  # ferido conversando/levantando
var _step := 0
var _wait := 0.0
var _fight: Array = []  # [infectado, id] dos feridos do encontro atual
var _fled: Array = []  # feridos de que o jogador fugiu (falta a fala "luta_fuga")
var _spawned: Array = []  # [pai, id] dos inimigos do mapa (morto = nó sumiu ou vida 0)


## Lista "inimigos" do JSON do mapa (vazia sem ela).
static func read_list(path: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return []
	var l: Variant = parsed.get("inimigos", [])
	return l if l is Array else []


## Centro da célula (inteiros: + 0,5, como as interações; frações: como vierem).
static func cell_point(c: Variant, cell_px: float) -> Vector2:
	if not (c is Array) or (c as Array).size() < 2:
		return Vector2.ZERO
	var v := Vector2(float(c[0]), float(c[1]))
	if v == v.floor():
		v += Vector2(0.5, 0.5)
	return v * cell_px


## Liga aos sinais do TurnController do mundo.
func bind(p_world: Node) -> void:
	world = p_world
	var t: TurnController = world.turn
	if t and not t.encounter_started.is_connected(_on_started):
		t.encounter_started.connect(_on_started)
		t.encounter_ended.connect(_on_ended)


## Cria um Infected por item da lista em parent (setup fica com a sala). Retorna os criados.
func spawn(list: Array, parent: Node) -> Array:
	var out: Array = []
	for d in list:
		if not (d is Dictionary):
			continue
		var t := String(d.get("tipo", ""))
		var id := String(d.get("id", ""))
		if not TYPES.has(t) or id == "" or parent.has_node(NodePath(id)):
			push_warning("Inimigos: item inválido ou repetido: %s" % [d])
			continue
		var e := Infected.new()
		e.name = id
		e.kind = TYPES[t]
		e.position = cell_point(d.get("celula"), cell)
		var dir := WorldMap.DIR_NAMES.find(String(d.get("dir", "")))
		if dir >= 0:
			e.dir8 = dir
			e.look = IsoMath.dir8_world(dir)
			e.facing = e.look
		var st := String(d.get("estado", ""))
		if REST_STATES.has(st):
			e.rest_state = REST_STATES[st]
		elif st != "":
			push_warning("Inimigos: estado inválido %s em %s" % [st, id])
		if d.has("raio"):
			e.wander_radius = float(d["raio"]) * cell
		e.sight_cone = true  # T-100: visão em cone pela direção do olhar
		parent.add_child(e)
		_spawned.append([parent, id])
		out.append(e)
	return out


func wounded() -> Array:
	return world.infected_list().filter(func(e): return is_instance_valid(e) and e.is_wounded())


## Por quadro (CampaignWorld._process): ver, conversa, levantar e o fim da fuga.
func tick(delta: float) -> void:
	if world == null or world.player == null or world.player.hp <= 0:
		return
	if _talk != null:
		_advance_talk(delta)
		return
	if world.turn.active:
		return
	_check_fled()
	if world.is_reading():
		return
	var p: Vector2 = world.player.global_position
	for e: Infected in wounded():
		if not e.can_interact():
			continue
		var d := p.distance_to(e.global_position)
		if d > SEE_CELLS * cell or not world.has_los(p, e.global_position):
			continue
		if d <= TALK_CELLS * cell and _seen.has(String(e.name)):
			start_talk(e)
			return
		if not _seen.has(String(e.name)):
			_seen[String(e.name)] = true
			world.show_line(LINE_SEE)
			return


## Começa a conversa (chegou perto ou USAR). Retorna se começou.
func start_talk(e: Infected) -> bool:
	if _talk != null or world.turn.active or not e.can_interact():
		return false
	_talk = e
	_step = 0
	_wait = 0.0
	_seen[String(e.name)] = true
	e.start_talk()
	world.show_line(LINE_TALK[0])
	return true


func is_talking() -> bool:
	return _talk != null


## Fala 1 → fala 2 → levanta ("ferido_ataque") → combate, cada passo depois de fechar a fala
## (e da animação de levantar).
func _advance_talk(delta: float) -> void:
	var e := _talk
	if not is_instance_valid(e) or e.hp <= 0 or world.turn.active:
		_talk = null
		return
	_wait = maxf(0.0, _wait - delta)
	if world.is_reading() or _wait > 0.0:
		return
	match _step:
		0:
			world.show_line(LINE_TALK[1])
			_step = 1
		1:
			_wait = e.rise()
			world.show_line(LINE_ATTACK)
			_step = 2
		_:
			_talk = null
			attack(e)


## Ferido em pé parte para cima: emboscada (ele age primeiro) ao alcance; senão persegue.
func attack(e: Infected) -> void:
	var p: Vector2 = world.player.global_position
	e.chase(p)
	if p.distance_to(e.global_position) <= Perception.join_px:
		world.turn.start(&"ambush", [e])


func _on_started(_kind: StringName) -> void:
	_fight.clear()
	for e in world.turn.participants:
		if is_instance_valid(e) and e.is_wounded():
			_fight.append([e, String(e.name)])
			_fled.erase(e)


func _on_ended(result: StringName) -> void:
	var won := false
	for f in _fight:
		var e: Variant = f[0]
		if not is_instance_valid(e) or e.hp <= 0:
			states[f[1]] = DEAD
			won = true
		elif result == &"fled" or result == &"lost":
			states[f[1]] = FLED
			_fled.append(e)
	_fight.clear()
	if won and result != &"dead":
		world.show_line(LINE_WIN)


## Fala de fuga: o ferido não persegue e o jogador se afastou (FLED_CELLS) ou saiu da vista.
func _check_fled() -> void:
	for e in _fled.duplicate():
		if not is_instance_valid(e) or e.hp <= 0:
			_fled.erase(e)
			continue
		if e.is_chasing():
			continue
		var p: Vector2 = world.player.global_position
		if p.distance_to(e.global_position) > FLED_CELLS * cell or not world.has_los(p, e.global_position):
			_fled.erase(e)
			world.show_line(LINE_FLED)


## Estado para o save do mapa. Ferido vivo na luta em curso (ex.: saiu pela porta) conta
## como fuga: na volta, em pé e sem a conversa.
func state() -> Dictionary:
	var s := states.duplicate()
	for sp in _spawned:
		if not is_instance_valid(sp[0]):
			continue
		var e := (sp[0] as Node).get_node_or_null(NodePath(sp[1]))
		if e == null or not is_instance_valid(e) or e.hp <= 0:
			s[sp[1]] = DEAD
	for f in _fight:
		if is_instance_valid(f[0]) and f[0].hp > 0 and not s.has(f[1]):
			s[f[1]] = FLED
	return s


## Restaura (checkpoint, save, chegada ao mapa): mortos saem; fugidos voltam em pé; os
## outros feridos voltam sentados, com a conversa do começo.
func apply_state(s: Variant) -> void:
	states = (s as Dictionary).duplicate() if s is Dictionary else {}
	_talk = null
	_fight.clear()
	_fled.clear()
	_seen.clear()
	for e in world.infected_list():
		if not is_instance_valid(e):
			continue
		var st := String(states.get(String(e.name), ""))
		if st == DEAD:
			e.knock_down(false)
		elif e.is_wounded():
			e.awake = st == FLED
			e.reset_state()
