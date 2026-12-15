class_name ReadingState
extends RefCounted
## Estado da leitura (T-059): caixa de diálogo (falas letra a letra) e tela de documento
## (papel com título, local e texto com rolagem). Sem nós: a GameUi guarda um destes e a
## ReadingView desenha. Textos dos documentos em data/i18n/<mapa>_<idioma>.json (documentos.<id>):
## os mapas da campanha (CAMPAIGN_TEXTS) e outras fontes de add_source (T-075).

const DOCS_PATH := "res://data/i18n/%s_%s.json"  # mapa, idioma
const CAMPAIGN_TEXTS: Array[String] = ["prologo", "floresta"]
const CHARS_PER_S := 45.0

enum Mode { NONE, DIALOGUE, DOCUMENT }

var mode := Mode.NONE
var lines: Array[String] = []
var index := 0  # fala atual
var shown := 0.0  # letras já à mostra na fala atual
var doc_id: StringName = &""
var doc := {}  # {titulo, local, texto}
var scroll := 0  # 1ª linha visível do texto do documento
var docs_read := 0
var docs_total := 0

static var _docs := {}
static var _docs_locale := ""
static var _extra_paths: Array[String] = []


## Documentos de todos os mapas da campanha + fontes extras, num só dicionário (id -> dados).
static func load_docs(locale := "") -> Dictionary:
	if locale == "":
		locale = UiText.current_locale()  # T-113: idioma atual
	if _docs_locale == locale:
		return _docs
	_docs_locale = locale
	_docs = {}
	for m in campaign_texts():
		_merge_file(_doc_path(m, locale))
	for p in _extra_paths:
		_merge_file(p)
	return _docs


## T-101: textos da campanha: CAMPAIGN_TEXTS e os "textos" de todos os mapas (data/mundo/*.json),
## sem repetir (a tela de inventário lê documentos de mapas por onde o jogador já passou).
static func campaign_texts() -> Array[String]:
	var out: Array[String] = CAMPAIGN_TEXTS.duplicate()
	for f in DirAccess.get_files_at(WorldMap.DIR):
		if f.get_extension() != "json":
			continue
		var m: Variant = JSON.parse_string(FileAccess.get_file_as_string(WorldMap.DIR + f))
		var t := String(m.get("textos", "")) if m is Dictionary else ""
		if t != "" and not out.has(t):
			out.append(t)
	return out


## Junta os documentos de outro arquivo de textos (ex.: de um mapa novo).
static func add_source(path: String) -> void:
	if not _extra_paths.has(path):
		_extra_paths.append(path)
	if _docs_locale != "":
		_merge_file(path)


## Total de documentos conhecidos (campanha inteira), para o contador.
static func docs_known() -> int:
	return load_docs().size()


## T-113: arquivo do idioma; sem ele, o pt_BR.
static func _doc_path(m: String, locale: String) -> String:
	var p := DOCS_PATH % [m, locale]
	return p if FileAccess.file_exists(p) else DOCS_PATH % [m, UiText.DEFAULT_LOCALE]


static func _merge_file(path: String) -> void:
	if not FileAccess.file_exists(path):
		push_warning("ReadingState: sem %s" % path)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary and parsed.get("documentos") is Dictionary:
		_docs.merge(parsed.documentos, true)


## Troca o que a fonte 3×5 não tem (travessão, reticências) por equivalentes.
static func clean(text: String) -> String:
	return text.replace("—", "-").replace("–", "-").replace("…", "...").replace("“", "\"").replace("”", "\"")


## Quebra o texto em linhas de até max_chars (por palavra; \n abre linha; palavra longa é cortada).
static func wrap(text: String, max_chars: int) -> PackedStringArray:
	var out: PackedStringArray = []
	max_chars = maxi(1, max_chars)
	for para in clean(text).split("\n"):
		var line := ""
		for w in para.split(" ", false):
			var word := String(w)
			while word.length() > max_chars:
				if line != "":
					out.append(line)
					line = ""
				out.append(word.substr(0, max_chars))
				word = word.substr(max_chars)
			if line == "":
				line = word
			elif line.length() + 1 + word.length() <= max_chars:
				line += " " + word
			else:
				out.append(line)
				line = word
		out.append(line)
	return out


## Primeiras n letras das linhas quebradas (o espaço/quebra entre linhas não conta).
static func reveal(wrapped: PackedStringArray, n: int) -> PackedStringArray:
	var out: PackedStringArray = []
	for l in wrapped:
		if n <= 0:
			break
		out.append(l.substr(0, n))
		n -= l.length()
	return out


static func visible_len(wrapped: PackedStringArray) -> int:
	var n := 0
	for l in wrapped:
		n += l.length()
	return n


func is_reading() -> bool:
	return mode != Mode.NONE


func open_dialogue(p_lines: Array) -> bool:
	lines.clear()
	for l in p_lines:
		if String(l).strip_edges() != "":
			lines.append(clean(String(l)))
	if lines.is_empty():
		return false
	mode = Mode.DIALOGUE
	index = 0
	shown = 0.0
	return true


## data: dados do documento ({titulo, local, texto}) vindos de quem chama; vazio = procura pelo id.
func open_document(id: StringName, data := {}) -> bool:
	var d = data if not data.is_empty() else load_docs().get(String(id))
	if not (d is Dictionary):
		return false  # id desconhecido: quem chamou recebe document_closed na hora
	mode = Mode.DOCUMENT
	doc_id = id
	doc = {titulo = clean(String(d.get("titulo", ""))), local = clean(String(d.get("local", ""))), texto = String(d.get("texto", ""))}
	scroll = 0
	return true


func current_line() -> String:
	return lines[index] if mode == Mode.DIALOGUE and index < lines.size() else ""


## Letras da fala atual (sem contar espaços de quebra: conta pelo texto inteiro).
func line_len() -> int:
	return current_line().length()


func line_done() -> bool:
	return int(shown) >= line_len()


func tick(delta: float) -> void:
	if mode == Mode.DIALOGUE and not line_done():
		shown = minf(float(line_len()), shown + CHARS_PER_S * delta)


## Clique/toque/E/Espaço no diálogo: completa a fala; se já completa, passa à próxima.
## Retorna true quando o diálogo acabou (fechou).
func advance() -> bool:
	if mode != Mode.DIALOGUE:
		return false
	if not line_done():
		shown = float(line_len())
		return false
	index += 1
	shown = 0.0
	if index >= lines.size():
		close()
		return true
	return false


## Rola o documento (em linhas), limitado a [0, max_scroll].
func scroll_by(step: int, max_scroll: int) -> void:
	scroll = clampi(scroll + step, 0, maxi(0, max_scroll))


func close() -> void:
	mode = Mode.NONE
	lines.clear()
	index = 0
	shown = 0.0
	doc = {}
	doc_id = &""
	scroll = 0
