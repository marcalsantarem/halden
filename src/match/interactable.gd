class_name Interactable
extends Node2D
## Ponto de interação do mundo (T-058), lido de `"interacoes"` do mapa
## (`data/mundo/prologo.json`): {"id", "celula": [x, y], "tipo": "fala" | "documento" | "item" |
## "cama" | "trilha" | "forcar", "fala", "documento", "item", "fala_depois", "so_dia", "so_noite",
## "fala_sem", "abre"}. T-071: "item" com "item": "pe_de_cabra"; "forcar" (contrato no topo de
## interactions.gd): "fala_sem" sem pé de cabra, "fala" ao forçar, "abre" = id do bloqueio.
## T-099: "item": "pistola" (carro de polícia) ou "balas", com "balas": quantas (contrato em
## interactions.gd).
## T-101: "bau" abre a tela do baú (contrato em interactions.gd).
## T-105: "salvar" grava o save e o checkpoint ali (contrato em interactions.gd).
## Fica no centro da célula, no grupo "interactable" (TestRoom.interactable_near acha o mais
## perto). Usar só avisa a sala (room.run_interaction); o efeito é da CAMPANHA (Interactions).
## T-120 (decisão 66): os tipos de GLINT_KINDS ganham um Glint (brilho periódico) no _ready;
## glints() diz se ainda brilha (item pego, documento lido e "forcar" feito apagam).

const KINDS: Array[StringName] = [&"fala", &"documento", &"item", &"cama", &"trilha", &"forcar", &"bau", &"salvar"]
## T-120: tipos que brilham (portas, trilhas, camas e falas não).
const GLINT_KINDS: Array[StringName] = [&"item", &"documento", &"salvar", &"bau", &"forcar"]
## T-120: tipos cujo brilho some depois de usados (salvar e baú brilham sempre).
const GLINT_ONCE: Array[StringName] = [&"item", &"documento", &"forcar"]

var id: StringName = &""
var kind: StringName = &"fala"
var cell := Vector2i.ZERO
var line_key := ""  # chave de "falas" (prologo_pt_BR.json)
var document: StringName = &""  # chave de "documentos"
var item: StringName = &""  # ex.: &"lanterna"
var line_after := ""  # fala depois do primeiro uso
var day_only := false
var night_only := false  # T-062: a cama só serve à noite
var line_without := ""  # T-071 "forcar": fala sem pé de cabra
var opens: StringName = &""  # T-071 "forcar"/T-073 "item": id do bloqueio que abre
var amount := -1  # T-099 "balas" do item (pistola/balas); -1 = padrão
var used := false
var room: Node = null


## Monta a partir do item de "interacoes" (célula de cell_px).
static func from_dict(d: Dictionary, cell_px := 16.0) -> Interactable:
	var it := Interactable.new()
	it.id = StringName(String(d.get("id", "")))
	it.kind = StringName(String(d.get("tipo", "fala")))
	var c: Array = d.get("celula", [0, 0])
	it.cell = Vector2i(int(c[0]), int(c[1]))
	it.position = (Vector2(it.cell) + Vector2(0.5, 0.5)) * cell_px
	it.line_key = String(d.get("fala", ""))
	it.document = StringName(String(d.get("documento", "")))
	it.item = StringName(String(d.get("item", "")))
	it.line_after = String(d.get("fala_depois", ""))
	it.day_only = bool(d.get("so_dia", false))
	it.night_only = bool(d.get("so_noite", false))
	it.line_without = String(d.get("fala_sem", ""))
	it.opens = StringName(String(d.get("abre", "")))
	it.amount = int(d.get("balas", -1))
	it.name = "Interacao_" + String(it.id)
	return it


func _ready() -> void:
	add_to_group(&"interactable")
	if GLINT_KINDS.has(kind):
		Glint.attach(self, id)


## T-120: ainda brilha? Item pego, documento lido (aqui ou já nas Interactions da sala) e
## "forcar" feito não; fora do horário (so_dia/so_noite) também não.
func glints() -> bool:
	if not GLINT_KINDS.has(kind):
		return false
	if GLINT_ONCE.has(kind) and used:
		return false
	if kind == &"documento" and document != &"" and room != null:
		var inter: Variant = room.get(&"interactions")
		if inter is Interactions and (inter as Interactions).docs_read.has(document):
			return false
	return can_interact()


## "so_dia": só de dia (sala com night = false); "so_noite": só à noite.
func can_interact() -> bool:
	if kind == &"forcar" and used:
		return false  # passagem já aberta
	if kind == &"item" and opens != &"" and used:
		return false  # T-080: item de uso único (a peça some, ex. pé de cabra): sem "E USAR"
	if room == null:
		return true
	var night := bool(room.get(&"night"))
	return not (day_only and night) and not (night_only and not night)


## Chave da fala agora: a de depois, se já usou e houver.
func current_line() -> String:
	return line_after if used and line_after != "" else line_key


func interact(_player: Node) -> void:
	if room != null and room.has_method(&"run_interaction"):
		room.run_interaction(self)
