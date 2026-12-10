class_name Interactions
extends RefCounted
## Efeito das interações do prólogo (T-058/T-061), só dados (testável fora da árvore):
## textos de `data/i18n/prologo_pt_BR.json`, documentos lidos e a fala "sem lanterna" (uma vez).
## run() aplica o efeito no jogador/objeto e devolve o que a interface mostra:
## {"lines": Array[String], "document": StringName, "event": &"" | &"sleep" | &"trail"}.

const TEXTS_PATH := "res://data/i18n/prologo_pt_BR.json"
const ITEM_FLASHLIGHT := &"lanterna"
## T-062: trilha à noite só avisa (sem evento); de dia, fala da placa e fim do prólogo.
const LINE_TRAIL_NIGHT := "trilha_bloqueada"
const LINE_TRAIL_DAY := "placa_trilha"
const LINE_BED := "cama"

var lines_by_key: Dictionary = {}  # "falas"
var documents: Dictionary = {}  # "documentos"
var docs_read: Array[StringName] = []
var no_light_said := false
## Fase da CAMPANHA (a sala atualiza): muda o efeito de cama e trilha.
var night := true


static func load_file(path := TEXTS_PATH) -> Interactions:
	var it := Interactions.new()
	var parsed: Variant = null
	if FileAccess.file_exists(path):
		parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		it.lines_by_key = parsed.get("falas", {})
		it.documents = parsed.get("documentos", {})
	return it


## Falas da chave (vazio se não existe).
func lines(key: String) -> Array[String]:
	var out: Array[String] = []
	for l in lines_by_key.get(key, []):
		out.append(String(l))
	return out


func documents_total() -> int:
	return documents.size()


## Marca o documento como lido (uma vez). Retorna se era novo.
func mark_read(doc: StringName) -> bool:
	if doc == &"" or docs_read.has(doc):
		return false
	docs_read.append(doc)
	return true


## F sem lanterna: a fala "sem_lanterna" só na primeira vez; depois, nada.
func no_flashlight() -> Array[String]:
	if no_light_said:
		var none: Array[String] = []
		return none
	no_light_said = true
	return lines("sem_lanterna")


func run(obj: Interactable, player: Node) -> Dictionary:
	var empty: Array[String] = []
	var out := {"lines": empty, "document": &"", "event": &""}
	match obj.kind:
		&"item":
			if not obj.used:
				give_item(obj.item, player)
				out.lines = lines(obj.line_key)
			else:
				out.lines = lines(obj.line_after if obj.line_after != "" else obj.line_key)
		&"documento":
			if obj.document != &"":
				mark_read(obj.document)
				out.document = obj.document
			else:
				out.lines = lines(obj.current_line())
		&"cama":
			if night:
				out.lines = lines(obj.line_key if obj.line_key != "" else LINE_BED)
				out.event = &"sleep"
		&"trilha":
			if night:
				out.lines = lines(LINE_TRAIL_NIGHT)
			else:
				out.lines = lines(obj.line_key if obj.line_key != "" else LINE_TRAIL_DAY)
				out.event = &"trail"
		_:
			out.lines = lines(obj.current_line())
	obj.used = true
	return out


## Dá o item ao jogador. Lanterna: passa a ter e já acende.
static func give_item(item: StringName, player: Node) -> void:
	if item == ITEM_FLASHLIGHT and player != null:
		player.has_flashlight = true
		player.set_flashlight(true)


## Estado para o save (só tipos de JSON).
func state() -> Dictionary:
	var docs: Array = []
	for d in docs_read:
		docs.append(String(d))
	return {"docs_read": docs, "no_light_said": no_light_said}


func apply_state(s: Dictionary) -> void:
	docs_read.clear()
	for d in s.get("docs_read", []):
		docs_read.append(StringName(String(d)))
	no_light_said = bool(s.get("no_light_said", false))
