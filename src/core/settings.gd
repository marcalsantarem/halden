class_name Settings
extends RefCounted
## Ajustes do jogador em `user://ajustes.cfg` (T-110). Seções: `audio` (volumes, Audio)
## e `ui` (texto e idioma, AG02). Cada `set_value` grava o arquivo na hora.
## Uso: `Settings.get_value("ui", "idioma", "pt_BR")`, `Settings.set_value("audio", "musica", 0.5)`.

const DEFAULT_PATH := "user://ajustes.cfg"

## Caminho do arquivo; os testes trocam por um temporário (`Settings.path = ...` ou use_file).
## Guardado no Engine (meta), não numa static var: no Godot 4.7 a inicialização estática do
## script pode rodar depois de uma atribuição feita de fora e desfazê-la.
static var path: String:
	get:
		return _path()
	set(value):
		Engine.set_meta(PATH_META, value)
		_cfg = null
const PATH_META := &"ashford_settings_path"
static var _cfg: ConfigFile = null
static var _cfg_path := ""


static func get_value(section: String, key: String, default: Variant = null) -> Variant:
	return _file().get_value(section, key, default)


static func set_value(section: String, key: String, value: Variant) -> void:
	_file().set_value(section, key, value)
	var err := _cfg.save(_path())
	if err != OK:
		push_warning("Settings: não gravou %s (erro %d)" % [_path(), err])


static func has_value(section: String, key: String) -> bool:
	return _file().has_section_key(section, key)


## Troca o arquivo (testes) e relê. Retorna o caminho anterior.
static func use_file(new_path: String) -> String:
	var old := _path()
	Engine.set_meta(PATH_META, new_path)
	reload()
	return old


## Relê o arquivo do disco (ou começa vazio se não existir).
static func reload() -> void:
	_cfg = ConfigFile.new()
	_cfg_path = _path()
	if FileAccess.file_exists(_cfg_path):
		_cfg.load(_cfg_path)


static func _path() -> String:
	return String(Engine.get_meta(PATH_META, DEFAULT_PATH))


static func _file() -> ConfigFile:
	if _cfg == null or _cfg_path != _path():
		reload()
	return _cfg
