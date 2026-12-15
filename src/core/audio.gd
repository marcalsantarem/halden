extends Node
## Autoload `Audio` (T-110, decisão 62). Toca os sons do manifesto `assets/audio/sons.json`
## (gerado pelo AG08). Id ausente, manifesto ausente ou arquivo não importado = silêncio, sem erro.
##
## API pública:
##   Audio.play(id, pos := null)      efeito; `pos` (Vector2) = posicional no mundo
##   Audio.play_ui(id)                som de interface (barramento UI)
##   Audio.set_ambient(id)            troca o laço de ambiente ("" para)
##   Audio.set_music(id)              troca a música ("" para)
##   Audio.set_volume(bus, linear)    0.0–1.0, salvo em user://ajustes.cfg (seção "audio")
##   Audio.volume(bus) -> float
## `bus`: "Master", "Efeitos", "Ambiente", "Música" (ou "Musica"), "UI"; maiúsculas e acento tanto faz.
##
## Navegador: o áudio só começa após o primeiro toque/clique/tecla (regra do browser).
## Antes disso, efeitos são descartados e ambiente/música ficam guardados até o desbloqueio.

signal unlocked_changed

const MANIFEST_PATH := "res://assets/audio/sons.json"
const SETTINGS_SECTION := "audio"
## Chave normalizada -> nome do barramento.
const BUSES := {
	"master": &"Master",
	"efeitos": &"Efeitos",
	"ambiente": &"Ambiente",
	"musica": &"Música",
	"ui": &"UI",
}
const DEFAULT_VOLUME := {"master": 1.0, "efeitos": 1.0, "ambiente": 0.8, "musica": 0.6, "ui": 0.8}
const POOL_SIZE := 12
const FADE_TIME := 1.2

var manifest: Dictionary = {}
## Falso no navegador até o primeiro gesto do jogador.
var unlocked := true
## Último pedido de ambiente/música (vale mesmo antes do desbloqueio).
var ambient_id := ""
var music_id := ""
## Últimos ids pedidos (tocados ou não, para testes e depuração), no máximo 32.
var history: PackedStringArray = []

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _pool2d: Array[AudioStreamPlayer2D] = []
var _ambient: AudioStreamPlayer
var _music: AudioStreamPlayer
var _playing_ambient := ""
var _playing_music := ""


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_buses()
	load_manifest()
	_load_volumes()
	unlocked = not OS.has_feature("web")
	_ambient = _make_player(&"Ambiente")
	_music = _make_player(&"Música")


func _input(event: InputEvent) -> void:
	if unlocked:
		return
	if (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey \
			or event is InputEventJoypadButton) and event.is_pressed():
		unlock()


## Libera o áudio (chamado no primeiro gesto no navegador) e inicia ambiente/música pendentes.
func unlock() -> void:
	if unlocked:
		return
	unlocked = true
	_apply_loop(_ambient, ambient_id, true)
	_apply_loop(_music, music_id, false)
	unlocked_changed.emit()


# --- API pública -------------------------------------------------------------

## Toca um efeito. `pos` Vector2 = posicional (AudioStreamPlayer2D). Retorna o player ou null.
func play(id: String, pos: Variant = null) -> Node:
	return _play(id, pos, bus_for(id))


## Som de interface: sempre no barramento UI.
func play_ui(id: String) -> Node:
	return _play(id, null, &"UI")


func _play(id: String, pos: Variant, bus: StringName) -> Node:
	_remember(id)
	var stream := _stream_for(id)
	if stream == null or not unlocked:
		return null
	var entry: Dictionary = manifest[id]
	var db := float(entry.get("volume_db", 0.0))
	if pos is Vector2 or pos is Vector2i:
		var p2 := _free_player_2d()
		p2.bus = bus
		p2.stream = stream
		p2.volume_db = db
		p2.position = Vector2(pos)  # filho de um Node: posição = global
		_start(p2)
		return p2
	var p := _free_player()
	p.bus = bus
	p.stream = stream
	p.volume_db = db
	_start(p)
	return p


## Fora da árvore (testes sem cena) só configura: o motor não toca.
func _start(p: Node) -> void:
	if p.is_inside_tree():
		p.play()


func set_ambient(id: String) -> void:
	ambient_id = id
	_apply_loop(_ambient, id, true)


func set_music(id: String) -> void:
	music_id = id
	_apply_loop(_music, id, false)


## Ao sair de uma cena: se após `delay` s não houver nó no grupo `group` (ex.: voltou ao menu),
## para ambiente e música. Troca de mapa (cena nova com o grupo) mantém o laço sem corte.
func release_loops_unless(group: StringName, delay := 0.5) -> void:
	if not is_inside_tree():
		return
	get_tree().create_timer(delay, true).timeout.connect(func():
		if get_tree().get_nodes_in_group(group).is_empty():
			set_ambient("")
			set_music(""))


func set_volume(bus: StringName, linear: float) -> void:
	var key := bus_key(bus)
	if key == "":
		return
	linear = clampf(linear, 0.0, 1.0)
	_apply_volume(key, linear)
	Settings.set_value(SETTINGS_SECTION, key, linear)


func volume(bus: StringName) -> float:
	var key := bus_key(bus)
	if key == "":
		return 0.0
	return float(Settings.get_value(SETTINGS_SECTION, key, DEFAULT_VOLUME[key]))


## Verdadeiro se o id existe no manifesto e o arquivo carregou.
func has_sound(id: String) -> bool:
	return _stream_for(id) != null


# --- Utilitários (públicos para testes) --------------------------------------

## "Música", "musica", &"MUSICA" -> "musica"; desconhecido -> "".
static func bus_key(bus: Variant) -> String:
	var s := String(bus).to_lower().replace("ú", "u").replace("Ú", "u").strip_edges()
	return s if BUSES.has(s) else ""


## Nome do barramento de um id pelo manifesto (padrão Efeitos).
func bus_for(id: String) -> StringName:
	var entry: Variant = manifest.get(id)
	if entry is Dictionary:
		var key := bus_key(entry.get("barramento", "efeitos"))
		if key != "" and key != "master":
			return BUSES[key]
	return &"Efeitos"


## Cria os barramentos que faltarem (o layout vem de default_bus_layout.tres).
static func ensure_buses() -> void:
	for key in ["efeitos", "ambiente", "musica", "ui"]:
		var name: StringName = BUSES[key]
		if AudioServer.get_bus_index(name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, name)
			AudioServer.set_bus_send(idx, &"Master")


func load_manifest(path := MANIFEST_PATH) -> void:
	manifest = {}
	_streams.clear()
	if not FileAccess.file_exists(path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary:
		manifest = data


# --- Interno -----------------------------------------------------------------

func _load_volumes() -> void:
	for key in BUSES:
		_apply_volume(key, volume(BUSES[key]))


func _apply_volume(key: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(BUSES[key])
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.001)))


func _apply_loop(player: AudioStreamPlayer, id: String, ambient: bool) -> void:
	var current := _playing_ambient if ambient else _playing_music
	if id == current and (id == "" or player.playing):
		return
	if not unlocked:
		return
	var stream := _stream_for(id, true)
	if ambient:
		_playing_ambient = id if stream != null else ""
	else:
		_playing_music = id if stream != null else ""
	if stream == null:
		player.stop()
		return
	player.stream = stream
	player.volume_db = float(manifest[id].get("volume_db", 0.0))
	player.bus = bus_for(id)
	_start(player)
	if is_inside_tree():
		var target := player.volume_db
		player.volume_db = -40.0
		create_tween().tween_property(player, "volume_db", target, FADE_TIME)


## Stream do id (sorteia entre as variações). `looped` liga o laço em WAV.
func _stream_for(id: String, looped := false) -> AudioStream:
	if id == "" or not manifest.has(id) or not manifest[id] is Dictionary:
		return null
	var entry: Dictionary = manifest[id]
	var paths: Array = []
	var variations: Variant = entry.get("variacoes")
	if variations is Array:
		for v in variations:
			var p := _variation_path(v)
			if p != "":
				paths.append(p)
	if paths.is_empty() and entry.has("arquivo"):
		paths.append(String(entry["arquivo"]))
	if paths.is_empty():
		return null
	var path: String = paths[randi() % paths.size()]
	var key := path + ("#loop" if looped else "")
	if not _streams.has(key):
		_streams[key] = _load_stream(path, looped)
	return _streams[key]


func _variation_path(v: Variant) -> String:
	if v is Dictionary:
		return String(v.get("arquivo", ""))
	var s := String(v)
	if s == "":
		return ""
	return s if s.begins_with("res://") else "res://assets/audio/%s.wav" % s.trim_suffix(".wav")


func _load_stream(path: String, looped: bool) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStream
	if stream is AudioStreamWAV:
		var wav := (stream as AudioStreamWAV).duplicate() as AudioStreamWAV
		if looped:
			if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
				wav.loop_begin = 0
				wav.loop_end = int(wav.get_length() * wav.mix_rate)
		else:
			wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
		return wav
	return stream


func _remember(id: String) -> void:
	history.append(id)
	if history.size() > 32:
		history.remove_at(0)


func _make_player(bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _free_player() -> AudioStreamPlayer:
	for p in _pool:
		if not p.playing:
			return p
	if _pool.size() < POOL_SIZE:
		var p := _make_player(&"Efeitos")
		_pool.append(p)
		return p
	return _pool[0]


func _free_player_2d() -> AudioStreamPlayer2D:
	for p in _pool2d:
		if not p.playing:
			return p
	if _pool2d.size() < POOL_SIZE:
		var p := AudioStreamPlayer2D.new()
		p.max_distance = 600.0
		p.attenuation = 1.5
		add_child(p)
		_pool2d.append(p)
		return p
	return _pool2d[0]
