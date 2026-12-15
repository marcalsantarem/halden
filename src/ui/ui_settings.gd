class_name UiSettings
## Ajustes da interface (T-111): tamanho do texto, idioma e ponte para o áudio.
## Persiste pelo `Settings` do núcleo (src/core/settings.gd, AG01) em user://ajustes.cfg, seção
## "ui" (chaves "texto" = normal/grande e "idioma"). Áudio só pelo autoload `Audio` (API pública);
## sem ele, nada toca e nada quebra (volume fica guardado na seção "audio").

const SECTION := "ui"
const KEY_TEXT := "texto"
const KEY_LOCALE := "idioma"
const TEXT_NORMAL := "normal"
const TEXT_LARGE := "grande"
const I18N_DIR := "res://data/i18n"
## Barramentos do áudio (BRF-106) na ordem das OPÇÕES.
const BUSES: Array[StringName] = [&"Master", &"Efeitos", &"Ambiente", &"Música"]
const VOLUME_STEP := 0.1

static var large_text := false  # texto GRANDE na leitura e no HUD
static var _loaded := false


static func get_value(section: String, key: String, default: Variant = null) -> Variant:
	return Settings.get_value(section, key, default)


static func set_value(section: String, key: String, value: Variant) -> void:
	Settings.set_value(section, key, value)


# --- Texto e idioma ---

## Lê os ajustes salvos e aplica: idioma dos textos e tamanho do texto.
static func apply() -> void:
	_loaded = true
	large_text = String(get_value(SECTION, KEY_TEXT, TEXT_NORMAL)) == TEXT_LARGE
	UiText.load_locale(locale())


static func ensure_loaded() -> void:
	if not _loaded:
		apply()


## Escala da fonte pixel para leitura e mensagens do HUD: 1 normal, 2 grande.
static func text_scale() -> int:
	return 2 if large_text else 1


static func set_large_text(on: bool) -> void:
	large_text = on
	set_value(SECTION, KEY_TEXT, TEXT_LARGE if on else TEXT_NORMAL)


## Idioma salvo; se não houver o arquivo de textos dele, o padrão.
static func locale() -> String:
	var l := String(get_value(SECTION, KEY_LOCALE, ""))
	if l.is_empty():
		l = _web_locale()
	return l if available_locales().has(l) else UiText.DEFAULT_LOCALE


## T-128: sem idioma salvo, no navegador vale o escolhido na página de apresentação
## (localStorage "ashford_idioma", mesma origem). Fora do navegador, "".
static func _web_locale() -> String:
	if not OS.has_feature("web"):
		return ""
	var v: Variant = JavaScriptBridge.eval(
		"(function(){try{return localStorage.getItem('ashford_idioma')||''}catch(e){return ''}})()", true)
	return String(v) if v is String else ""


static func set_locale(l: String) -> void:
	if not available_locales().has(l):
		return
	set_value(SECTION, KEY_LOCALE, l)
	UiText.load_locale(l)


## Idiomas com data/i18n/ui_<idioma>.json, o padrão primeiro.
static func available_locales() -> PackedStringArray:
	var out: PackedStringArray = []
	for f in DirAccess.get_files_at(I18N_DIR):
		var name := String(f).trim_suffix(".remap")
		if name.begins_with("ui_") and name.ends_with(".json"):
			var l := name.trim_prefix("ui_").trim_suffix(".json")
			if not out.has(l):
				out.append(l)
	out.sort()
	if out.has(UiText.DEFAULT_LOCALE):
		out.remove_at(out.find(UiText.DEFAULT_LOCALE))
	out.insert(0, UiText.DEFAULT_LOCALE)
	return out


## Nome do idioma como aparece no seletor (chave lang.name do próprio arquivo).
static func locale_name(l: String) -> String:
	var f := FileAccess.open(UiText.PATH % l, FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary and d.has("lang.name"):
			return String(d["lang.name"])
	return l.to_upper()


# --- Áudio (autoload Audio, AG01) ---

static func audio() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null(^"Audio")


static func play_ui(id: StringName) -> void:
	var a := audio()
	if a and a.has_method(&"play_ui"):
		a.call(&"play_ui", id)


static func set_music(id: StringName) -> void:
	var a := audio()
	if a and a.has_method(&"set_music"):
		a.call(&"set_music", id)


## Volume (0..1) do barramento. Sem Audio, o valor guardado na seção "audio" (ou 1).
static func volume(bus: StringName) -> float:
	var a := audio()
	if a and a.has_method(&"volume"):
		return clampf(float(a.call(&"volume", bus)), 0.0, 1.0)
	return clampf(float(get_value("audio", _bus_key(bus), 1.0)), 0.0, 1.0)


static func set_volume(bus: StringName, linear: float) -> void:
	var v := snappedf(clampf(linear, 0.0, 1.0), 0.01)
	var a := audio()
	if a and a.has_method(&"set_volume"):
		a.call(&"set_volume", bus, v)
		return
	set_value("audio", _bus_key(bus), v)


static func _bus_key(bus: StringName) -> String:
	return String(bus).to_lower().replace("ú", "u")
