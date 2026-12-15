class_name MatchAudio
extends Node
## Sons da partida (T-110, decisão 62): liga os eventos do mundo ao autoload Audio.
## Filho da sala (TestRoom/CampaignWorld). Sem os .wav, o Audio fica em silêncio.
## - Passos por tipo de chão (WorldMap.floor_at -> surface_for), pela distância andada.
## - Combate (TurnController.action_resolved): tiro posicional, clique seco, recarga, golpe,
##   empurrão, ataque e dano do infectado (action_sounds). Música "musica_tensao" no encontro.
## - Infectados: alerta (sinal alerted), morte (downed); gemido perto e fala do ferido no Infected.
## - Jogador: dano/morte pela queda da vida; respiração ferida com pouca vida.
## - Ambiente por mapa e fase (ambient_for). Interações: interaction_sound (CampaignWorld).
## Tiro/recarga na exploração: TestRoom._explore_shoot chama explore_shot_sound.

const GROUP := &"match_audio"
## Passo a cada tantos px andados.
const STEP_PX := {"walk": 24.0, "run": 34.0, "crouch": 18.0}
const CROUCH_STEP_DB := -10.0
const ALERT_COOLDOWN_S := 2.5
## Respiração ferida: abaixo desta fração da vida, a cada BREATH_S.
const BREATH_HP := 0.3
const BREATH_S := 5.0
const SCAN_S := 0.5
## Mapas de floresta/estrada de serviço (ambiente "amb_floresta").
const FOREST_MAPS := ["floresta"]
## Músicas que a partida liga; ao sair, só estas param (a do título/fim do Ato I fica).
const MATCH_MUSIC := ["musica_tensao"]
## Espera antes de soltar os laços: troca de mapa traz outro MatchAudio e mantém o ambiente.
const RELEASE_S := 0.5

const SURFACE_WOOD := ["assoalho", "deck", "madeira", "carpete", "tapete", "lanchonete", "motel", "igreja"]
const SURFACE_HARD := ["asfalto", "calcada", "meiofio", "faixa", "concreto", "entrada", "escritorio",
	"banheiro", "porcelanato", "hidraulico", "linoleo", "terracota", "piso", "posto"]
const SURFACE_DIRT := ["grama", "terra", "lama", "trilha", "cascalho", "mata", "folha", "caminho"]

var room: Node = null
var _player: Node2D = null
var _last_pos := Vector2.ZERO
var _step_acc := 0.0
var _last_hp := -1
var _breath_t := 0.0
var _scan_t := 0.0
var _alert_t := {}  # infectado (id) -> tempo do último alerta
var _connected := {}
var _clock := 0.0


## Cria e liga à sala (chamado no _ready da TestRoom).
static func attach(p_room: Node) -> MatchAudio:
	var m := MatchAudio.new()
	m.name = "MatchAudio"
	m.room = p_room
	p_room.add_child(m)
	return m


func _ready() -> void:
	add_to_group(GROUP)
	_player = room.get(&"player") if room else null
	if _player:
		_last_pos = _player.global_position
		_last_hp = int(_player.get(&"hp"))
	var turn: Node = room.get(&"turn") if room else null
	if turn:
		turn.action_resolved.connect(_on_action)
		turn.encounter_started.connect(func(_k): Audio.set_music("musica_tensao"))
		turn.encounter_ended.connect(func(_r): Audio.set_music(""))
	_scan()


## T-121 (L1): não usa Audio.release_loops_unless, que cortava a música do menu tocada nesse meio-tempo.
func _exit_tree() -> void:
	stop_match_music(Audio)
	if not Audio.is_inside_tree():
		return
	var tree := Audio.get_tree()
	tree.create_timer(RELEASE_S, true).timeout.connect(func():
		settle_loops(Audio, not tree.get_nodes_in_group(GROUP).is_empty()))


func _process(delta: float) -> void:
	_clock += delta
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = SCAN_S
		_scan()
	if _player == null or not is_instance_valid(_player):
		return
	_track_hp(delta)
	_track_steps()


## Infectados novos (sinais) e ambiente atual.
func _scan() -> void:
	if room == null:
		return
	if room.has_method(&"infected_list"):
		for e in room.infected_list():
			if is_instance_valid(e) and not _connected.has(e.get_instance_id()):
				_connected[e.get_instance_id()] = true
				e.alerted.connect(_on_alerted)
				e.downed.connect(_on_downed)
	var map: Variant = room.get(&"map")
	var interior: bool = map != null and bool(map.interior)
	var map_id := String(map.id) if map != null else ""
	Audio.set_ambient(ambient_for(map_id, interior, bool(room.get(&"night"))))


func _track_hp(delta: float) -> void:
	var hp := int(_player.get(&"hp"))
	if _last_hp >= 0 and hp < _last_hp:
		Audio.play("morte_jogador" if hp <= 0 else "dano_jogador")
	_last_hp = hp
	var max_hp := maxi(int(_player.get(&"max_hp")), 1)
	if hp > 0 and float(hp) / max_hp <= BREATH_HP:
		_breath_t -= delta
		if _breath_t <= 0.0:
			_breath_t = BREATH_S
			Audio.play("respirar_ferido")
	else:
		_breath_t = 0.0


func _track_steps() -> void:
	var pos := _player.global_position
	var moved := pos.distance_to(_last_pos)
	_last_pos = pos
	if int(_player.get(&"hp")) <= 0 or moved > 40.0:  # teletransporte (save, viagem): não conta
		_step_acc = 0.0
		return
	_step_acc += moved
	var gait := "crouch" if _player.get(&"crouching") else ("run" if _player.get(&"running") else "walk")
	if _step_acc < STEP_PX[gait]:
		return
	_step_acc = 0.0
	var p := Audio.play(step_id(surface_at(pos)))
	if p != null and gait == "crouch":
		p.set(&"volume_db", float(p.get(&"volume_db")) + CROUCH_STEP_DB)


## Superfície sob o ponto: "terra", "asfalto" ou "madeira".
func surface_at(pos: Vector2) -> String:
	var map: Variant = room.get(&"map") if room else null
	if map == null:
		return "terra"
	return surface_for(map.floor_at(pos), bool(map.interior))


func _on_action(info: Dictionary) -> void:
	var ppos := pos_of(_player) if _player else Vector2.ZERO
	for s in action_sounds(info, ppos):
		Audio.play(s[0], s[1])


func _on_alerted(e: Node2D, _reason: StringName) -> void:
	var k := e.get_instance_id()
	if _clock - float(_alert_t.get(k, -100.0)) < ALERT_COOLDOWN_S:
		return
	_alert_t[k] = _clock
	Audio.play("infectado_alerta", pos_of(e))


func _on_downed(e: Node2D) -> void:
	Audio.play("infectado_morte", pos_of(e))


# --- Regras puras (testes) ---------------------------------------------------

## Para a música se for da partida (tensão); outra (ex.: "musica_menu") segue tocando.
static func stop_match_music(audio: Node) -> void:
	if MATCH_MUSIC.has(String(audio.get(&"music_id"))):
		audio.call(&"set_music", "")


## Depois da saída: sem partida na árvore (voltou ao menu/fim do Ato I), para o ambiente e a música
## da partida. Com partida (troca de mapa), mantém o laço.
static func settle_loops(audio: Node, match_alive: bool) -> void:
	if match_alive:
		return
	audio.call(&"set_ambient", "")
	stop_match_music(audio)

## Posição no mundo do nó, mesmo fora da árvore (testes).
static func pos_of(n: Node2D) -> Vector2:
	return n.global_position if n.is_inside_tree() else n.position


static func step_id(surface: String) -> String:
	return "passo_" + surface


## Peça de chão do kit -> superfície do passo. Sem peça: interior madeira, fora terra.
static func surface_for(piece: String, interior := false) -> String:
	for list_surface in [[SURFACE_WOOD, "madeira"], [SURFACE_HARD, "asfalto"], [SURFACE_DIRT, "terra"]]:
		for word in list_surface[0]:
			if piece.contains(word):
				return list_surface[1]
	return "madeira" if interior else "terra"


## Ambiente do mapa: interior; chuva fora à noite (prólogo); floresta; ruas/estrada de dia: vento;
## sala de teste (sem mapa): noite.
static func ambient_for(map_id: String, interior: bool, night: bool) -> String:
	if interior:
		return "amb_interior"
	if map_id == "":
		return "amb_noite"
	if night:
		return "amb_chuva"
	if FOREST_MAPS.has(map_id):
		return "amb_floresta"
	return "amb_vento"


## Sons de um info do TurnController.action_resolved: [[id, pos]].
static func action_sounds(info: Dictionary, player_pos: Vector2) -> Array:
	var out: Array = []
	var actor: Variant = info.get("actor")
	var target: Variant = info.get("target")
	var tpos: Variant = pos_of(target) if target is Node2D and is_instance_valid(target) else null
	if actor is Node2D:  # infectado agindo
		if info.get("action") in [&"attack", &"grab"]:
			out.append(["infectado_ataque", pos_of(actor)])
		elif info.get("action") == &"scream":
			out.append(["infectado_alerta", pos_of(actor)])
		return out
	if not info.get("ok", false):
		return out
	match info.get("action"):
		&"shoot":
			if info.get("melee", false):
				out.append(["golpe_pe_de_cabra", player_pos])
			elif info.get("dry", false):
				out.append(["pistola_vazia", player_pos])
			else:
				out.append(["tiro_pistola", player_pos])
			if info.get("hit", false) and not info.get("downed", false) and tpos != null:
				out.append(["infectado_dano", tpos])
		&"reload":
			out.append(["recarga_pistola", player_pos])
		&"push":
			out.append(["empurrao", player_pos])
	return out


## Tiro na exploração (TestRoom._explore_shoot): resultado -> id ("" = nenhum).
static func explore_shot_sound(result: StringName) -> String:
	match result:
		&"shot":
			return "tiro_pistola"
		&"reload":
			return "recarga_pistola"
		&"dry":
			return "pistola_vazia"
	return ""


## Som de uma interação (CampaignWorld.run_interaction). fresh: item pego agora.
static func interaction_sound(kind: StringName, fresh: bool, result: Dictionary, line_key := "") -> String:
	match kind:
		&"item":
			return "item_pegar" if fresh else ""
		&"documento":
			return "documento_abrir" if result.get("document", &"") != &"" else ""
		&"bau":
			return "bau"
		&"salvar":
			return "salvar" if result.get("event", &"") == Interactions.EVENT_SAVE else ""
		&"forcar":
			return "forcar" if result.get("event", &"") == &"force" else "porta_trancada"
		&"porta":
			return "porta_abrir"
	return "porta_trancada" if line_key.contains("trancad") else ""
