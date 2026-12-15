class_name UiText
## Textos da interface (chaves em data/i18n/ui_<idioma>.json). Chave faltando no idioma cai no
## pt_BR (T-113); sem ela também, devolve a própria chave.

const PATH := "res://data/i18n/ui_%s.json"
const DEFAULT_LOCALE := "pt_BR"

static var _strings := {}
static var _fallback := {}  # pt_BR, quando o idioma é outro
static var _locale := ""


static func load_locale(locale := DEFAULT_LOCALE) -> void:
	_locale = locale
	_strings = _read(PATH % locale)
	_fallback = {} if locale == DEFAULT_LOCALE else _read(PATH % DEFAULT_LOCALE)


static func _read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("UiText: sem %s" % path)
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


## Idioma carregado (o padrão, se nada foi carregado ainda).
static func current_locale() -> String:
	return _locale if _locale != "" else DEFAULT_LOCALE


## T-113: caminho de textos no idioma atual: ".../<nome>_pt_BR.json" vira ".../<nome>_<idioma>.json"
## se o arquivo existir; senão, o próprio caminho (pt_BR).
static func localized_path(path: String) -> String:
	var suffix := "_%s.json" % DEFAULT_LOCALE
	if current_locale() == DEFAULT_LOCALE or not path.ends_with(suffix):
		return path
	var p := path.trim_suffix(suffix) + "_%s.json" % current_locale()
	return p if FileAccess.file_exists(p) else path


## Texto da chave, com {nome} trocado pelos valores de args.
static func t(key: String, args := {}) -> String:
	if _locale == "":
		load_locale()
	var s: String = String(_strings.get(key, _fallback.get(key, key)))
	for k in args:
		s = s.replace("{%s}" % k, str(args[k]))
	return s


static func all_keys() -> Array:
	if _locale == "":
		load_locale()
	return _strings.keys()
