class_name UiText
## Textos da interface (chaves em data/i18n/ui_<idioma>.json). Sem a chave, devolve a própria chave.

const PATH := "res://data/i18n/ui_%s.json"
const DEFAULT_LOCALE := "pt_BR"

static var _strings := {}
static var _locale := ""


static func load_locale(locale := DEFAULT_LOCALE) -> void:
	_locale = locale
	_strings = {}
	var f := FileAccess.open(PATH % locale, FileAccess.READ)
	if f == null:
		push_warning("UiText: sem %s" % (PATH % locale))
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		_strings = parsed


## Texto da chave, com {nome} trocado pelos valores de args.
static func t(key: String, args := {}) -> String:
	if _locale == "":
		load_locale()
	var s: String = String(_strings.get(key, key))
	for k in args:
		s = s.replace("{%s}" % k, str(args[k]))
	return s


static func all_keys() -> Array:
	if _locale == "":
		load_locale()
	return _strings.keys()
