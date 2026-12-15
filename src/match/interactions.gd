class_name Interactions
extends RefCounted
## Efeito das interações do prólogo (T-058/T-061), só dados (testável fora da árvore):
## textos de `data/i18n/prologo_pt_BR.json`, documentos lidos e a fala "sem lanterna" (uma vez).
## run() aplica o efeito no jogador/objeto e devolve o que a interface mostra:
## {"lines": Array[String], "document": StringName, "event": &"" | &"sleep" | &"trail" | &"force",
##  "opens": StringName}.
##
## T-071 pé de cabra:
## - {"tipo": "item", "item": "pe_de_cabra", "fala"}: entra em player.weapons como &"crowbar"
##   (arma branca de data/combate_ato1.json); sem arma em mãos, já equipa.
## - {"id", "celula", "tipo": "forcar", "fala_sem", "fala", "abre": "<bloqueio>"}: sem pé de
##   cabra → falas de "fala_sem" (nada muda; pode tentar de novo). Com → animação "use", anel de
##   barulho médio (FORCE_NOISE_PX), falas de "fala", "abre" entra em `opened` (vai no save via
##   state()), event &"force" e "opens" no resultado; a sala com open_passage(id) é chamada.
##   Depois de aberto o ponto não é mais usável (Interactable.can_interact).
## - T-073: {"tipo": "item", ..., "abre": "<bloqueio>"}: ao pegar, o bloqueio abre (open_block) e a
##   peça do item no mapa (ex.: "pe_de_cabra_bancada_x" com "bloqueio") some; vai no save.
## - Contrato do bloqueio no mapa (lado da sala/WorldMap): objetos de "objetos" com
##   "bloqueio": "<id>" formam a passagem fechada; opcional "peca_aberta": "<peça do kit>".
##   Aberto: o objeto some (colisão e desenho) ou vira "peca_aberta" (sólida ou não pelo kit).
##   open_objects(objetos, opened) aplica isso à lista crua de "objetos" antes de montar o
##   mapa (ao carregar o save e ao abrir: refazer Walls.rects e o desenho).
##
## T-099 pistola e munição (decisões 52 e 56):
## - {"tipo": "item", "item": "pistola", "balas"?: n, "fala", "fala_depois"?} (carro de polícia):
##   a pistola entra em player.weapons como &"pistol" e vai para a mão; vem com n balas (padrão
##   PISTOL_AMMO, curto): enchem o tambor (até a capacidade) e o resto vai para a reserva.
## - {"tipo": "item", "item": "balas", "balas": n, "fala"}: n balas na reserva (padrão AMMO_PICKUP).
## - Inventário (pistola, tambor, reserva, curativos) vai no save pelo SaveState (PLAYER_PROPS e
##   ITEM_PROPS); a tela de inventário é da interface.
##
## T-101 baú (decisão 56): {"id", "celula", "tipo": "bau"}: run() não muda nada no mundo (nem
##   marca usado) e devolve event &"chest"; a interface abre a tela de guardar/retirar. O conteúdo
##   é um só para todos os baús (`chest`: item -> quantidade) e vai no save em state()["bau"].
##   Itens do baú (CHEST_ITEMS): "pistola", "pe_de_cabra", "faca" (armas, 0/1), "balas" (a
##   reserva; guarda e retira tudo de uma vez), "curativo" e "kit" (1 por vez). A lanterna não
##   vai para o baú. Guardar a arma em mãos deixa o jogador sem arma; o tambor fica com ele.
##   chest_store/chest_take/chest_carried são a API da interface.
##
## T-105 salvar (decisão 61): {"id", "celula", "tipo": "salvar", "fala"?} (ex.: na igreja).
##   run() não muda nada no mundo (nem marca usado: usável quantas vezes quiser) e devolve
##   event &"save" com as falas de "fala" (se houver). A sala (CampaignWorld.run_interaction)
##   grava o save completo e o checkpoint de derrota ali e junta a confirmação SAVE_DONE_KEY
##   (data/i18n/ui_pt_BR.json) às falas. Em luta ou morto não salva (nada acontece).
##
## T-137 faca (decisão 74): {"tipo": "item", "item": "faca", "fala"} (cozinha da Lareira): entra em
##   player.weapons como &"knife" (números do Ato II: CombatData.load_act2); sem arma em mãos, já
##   equipa. Como o pé de cabra, não troca a arma em mãos; a troca é livre no HUD.
##
## T-089 placas: "placas" dos textos (objeto chave → texto) viram fala curta pela chave
## "placa:<textos>.<placa>" (ex.: "placa:posto.entrada" lê placas.entrada de
## data/i18n/posto_pt_BR.json). "+" junta chaves numa leitura só: "placa:posto.posto+posto_avistar"
## mostra a placa e depois a fala.

const TEXTS_PATH := "res://data/i18n/prologo_pt_BR.json"
const ITEM_FLASHLIGHT := &"lanterna"
## T-062: trilha à noite só avisa (sem evento); de dia, fala da placa e fim do prólogo.
const LINE_TRAIL_NIGHT := "trilha_bloqueada"
const LINE_TRAIL_DAY := "placa_trilha"
const LINE_BED := "cama"
## T-071: item do mapa → arma de CombatData; barulho ao forçar (entre corrida 85 e tiro 200).
const ITEM_CROWBAR := &"pe_de_cabra"
## T-086: curativo da gaveta do caixa do posto (decisão 50): +1 em player.bandages.
const ITEM_BANDAGE := &"curativo"
const ITEM_MEDKIT := &"kit"  # T-104: kit de primeiros socorros (soma em player.medkits)
const WEAPON_CROWBAR := &"crowbar"
const ITEM_KNIFE := &"faca"  # T-137
const WEAPON_KNIFE := &"knife"
## T-099: pistola do carro de polícia e munição avulsa.
const ITEM_PISTOL := &"pistola"
const ITEM_AMMO := &"balas"
const WEAPON_PISTOL := &"pistol"
const PISTOL_AMMO := 7
const AMMO_PICKUP := 6
const FORCE_NOISE_PX := 140.0
## T-101: baú (evento da interação) e itens que ele aceita, na ordem da tela.
const EVENT_CHEST := &"chest"
const CHEST_ITEMS: Array[StringName] = [&"pistola", &"pe_de_cabra", &"faca", &"balas", &"curativo", &"kit"]
## Item do baú -> arma do jogador (CombatData).
const CHEST_WEAPONS := {&"pistola": &"pistol", &"pe_de_cabra": &"crowbar", &"faca": &"knife"}
## T-105: evento do ponto de salvar.
const EVENT_SAVE := &"save"
## T-089: chave de fala que lê "placas" de SIGN_TEXTS_FMT % <textos>.
const SIGN_PREFIX := "placa:"
const SIGN_TEXTS_FMT := "res://data/i18n/%s_pt_BR.json"

var lines_by_key: Dictionary = {}  # "falas"
var signs: Dictionary = {}  # T-089: <textos> -> "placas" (lido na primeira vez)
var documents: Dictionary = {}  # "documentos"
var docs_read: Array[StringName] = []
var no_light_said := false
## T-071: bloqueios já forçados (ids de "abre").
var opened: Array[StringName] = []
## Fase da CAMPANHA (a sala atualiza): muda o efeito de cama e trilha.
var night := true
## T-101: conteúdo do baú (compartilhado por todos): item -> quantidade (só os > 0).
var chest: Dictionary = {}


static func load_file(path := TEXTS_PATH) -> Interactions:
	path = UiText.localized_path(path)  # T-113: idioma atual
	var it := Interactions.new()
	var parsed: Variant = null
	if FileAccess.file_exists(path):
		parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		it.lines_by_key = parsed.get("falas", {})
		it.documents = parsed.get("documentos", {})
	return it


## Falas da chave (vazio se não existe). T-089: "placa:<textos>.<placa>" e chaves juntas por "+".
func lines(key: String) -> Array[String]:
	var out: Array[String] = []
	for k in key.split("+", false):
		if k.begins_with(SIGN_PREFIX):
			var t := sign_text(k)
			if t != "":
				out.append(t)
		else:
			for l in lines_by_key.get(k, []):
				out.append(String(l))
	return out


## Texto da placa "placa:<textos>.<placa>" (vazio se não existe).
func sign_text(key: String) -> String:
	var rest := key.trim_prefix(SIGN_PREFIX)
	var dot := rest.find(".")
	if dot <= 0:
		return ""
	var file := rest.left(dot)
	if not signs.has(file):
		var path := UiText.localized_path(SIGN_TEXTS_FMT % file)  # T-113
		var parsed: Variant = null
		if FileAccess.file_exists(path):
			parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		var placas: Variant = parsed.get("placas", {}) if parsed is Dictionary else {}
		signs[file] = placas if placas is Dictionary else {}
	return String((signs[file] as Dictionary).get(rest.substr(dot + 1), ""))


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
	var out := {"lines": empty, "document": &"", "event": &"", "opens": &""}
	match obj.kind:
		&"item":
			if not obj.used:
				give_item(obj.item, player, obj.amount)
				out.lines = lines(obj.line_key)
				if obj.opens != &"":  # T-073: a peça do item some do mapa (bloqueio)
					open_block(obj.opens, player)
					out.opens = obj.opens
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
		&"bau":
			out.event = EVENT_CHEST
			return out  # nada muda no mundo; a interface abre a tela do baú
		&"salvar":
			out.event = EVENT_SAVE
			out.lines = lines(obj.line_key)
			return out  # T-105: a sala salva; usável de novo
		&"forcar":
			if not has_crowbar(player):
				out.lines = lines(obj.line_without)
				return out  # não marca como usado: tenta de novo com o pé de cabra
			if not obj.used:
				force(obj, player)
				out.event = &"force"
				out.opens = obj.opens
				out.lines = lines(obj.line_key)
		_:
			out.lines = lines(obj.current_line())
	obj.used = true
	return out


## Dá o item ao jogador. Lanterna: passa a ter e já acende. Pé de cabra: arma branca (equipa
## se estiver sem arma em mãos). Curativo: mais um item de cura. T-099: pistola (vai para a mão,
## com amount balas; -1 = PISTOL_AMMO) e balas (amount na reserva; -1 = AMMO_PICKUP).
static func give_item(item: StringName, player: Node, amount := -1) -> void:
	if player == null:
		return
	if item == ITEM_FLASHLIGHT:
		player.has_flashlight = true
		player.set_flashlight(true)
	elif item == ITEM_BANDAGE:
		player.bandages += 1
	elif item == ITEM_MEDKIT:
		player.medkits += 1
	elif item == ITEM_PISTOL:
		player.add_weapon(WEAPON_PISTOL)
		player.equip(WEAPON_PISTOL)
		add_ammo(player, PISTOL_AMMO if amount < 0 else amount, true)
	elif item == ITEM_AMMO:
		add_ammo(player, AMMO_PICKUP if amount < 0 else amount, false)
	elif item == ITEM_CROWBAR or item == ITEM_KNIFE:
		var w := WEAPON_CROWBAR if item == ITEM_CROWBAR else WEAPON_KNIFE
		player.add_weapon(w)
		if player.equipped == &"":
			player.equip(w)


## Balas para o jogador: com load, enchem o tambor primeiro (até a capacidade); o resto vai
## para a reserva.
static func add_ammo(player: Node, n: int, load: bool) -> void:
	if n <= 0:
		return
	if load:
		var put := mini(n, maxi(0, int(player.mag_capacity) - int(player.mag)))
		player.mag += put
		n -= put
	player.reserve += n


static func has_crowbar(player: Node) -> bool:
	return player != null and (player.weapons as Array).has(WEAPON_CROWBAR)


func is_open(block: StringName) -> bool:
	return opened.has(block)


## Força a passagem: animação de uso, barulho médio, marca aberta e avisa a sala.
func force(obj: Interactable, player: Node) -> void:
	if player != null and player.has_method(&"play_action"):
		player.play_action(&"use")
	if player is Node2D and player.is_inside_tree():
		NoiseEmitter.broadcast(player, player.global_position, FORCE_NOISE_PX, player)
	open_block(obj.opens, player)


## Marca o bloqueio como aberto (vai no save) e avisa a sala para refazer o mapa. T-073: também
## no "item" com "abre" (a peça do item, ex. pé de cabra na bancada, some ao pegar).
func open_block(block: StringName, player: Node) -> void:
	if block != &"" and not opened.has(block):
		opened.append(block)
	if player == null:
		return
	var room: Variant = player.get(&"room")
	if room is Object and is_instance_valid(room) and room.has_method(&"open_passage"):
		room.open_passage(block)


## Aplica os bloqueios abertos à lista crua de "objetos" do mapa (contrato no topo): o objeto
## com "bloqueio" aberto some ou vira "peca_aberta". Devolve uma cópia.
static func open_objects(objects: Array, open_ids: Array) -> Array:
	var ids: Array[String] = []
	for b in open_ids:
		ids.append(String(b))
	var out: Array = []
	for o in objects:
		if o is Dictionary and ids.has(String(o.get("bloqueio", ""))) and String(o.get("bloqueio", "")) != "":
			if String(o.get("peca_aberta", "")) == "":
				continue
			var d: Dictionary = o.duplicate(true)
			d["peca"] = d["peca_aberta"]
			d.erase("bloqueio")
			d.erase("peca_aberta")
			out.append(d)
		else:
			out.append(o.duplicate(true) if o is Dictionary else o)
	return out


# --- Baú (T-101) ---

## Quanto o jogador carrega do item do baú (armas: 0/1; balas: a reserva).
static func chest_carried(player: Node, item: StringName) -> int:
	if player == null:
		return 0
	if CHEST_WEAPONS.has(item):
		return 1 if (player.weapons as Array).has(CHEST_WEAPONS[item]) else 0
	match item:
		&"balas":
			return int(player.reserve)
		&"curativo":
			return int(player.bandages)
		&"kit":
			return int(player.medkits)
	return 0


func chest_count(item: StringName) -> int:
	return int(chest.get(String(item), 0))


## Leva do jogador para o baú (armas e curas: 1; balas: todas). Retorna quantos foram.
func chest_store(player: Node, item: StringName) -> int:
	var have := chest_carried(player, item)
	if have <= 0 or not CHEST_ITEMS.has(item):
		return 0
	var n := have if item == ITEM_AMMO else 1
	if CHEST_WEAPONS.has(item):
		var w: StringName = CHEST_WEAPONS[item]
		if player.equipped == w:
			player.equip(&"")
		(player.weapons as Array).erase(w)
	else:
		_add_carried(player, item, -n)
	_add_chest(item, n)
	return n


## Leva do baú para o jogador (armas e curas: 1; balas: todas). Arma retirada vai para a mão se
## ele estiver sem arma. Retorna quantos foram.
func chest_take(player: Node, item: StringName) -> int:
	var have := chest_count(item)
	if have <= 0 or player == null:
		return 0
	var n := have if item == ITEM_AMMO else 1
	if CHEST_WEAPONS.has(item):
		var w: StringName = CHEST_WEAPONS[item]
		if (player.weapons as Array).has(w):
			return 0
		player.add_weapon(w)
		if player.equipped == &"":
			player.equip(w)
	else:
		_add_carried(player, item, n)
	_add_chest(item, -n)
	return n


func _add_chest(item: StringName, n: int) -> void:
	var v := chest_count(item) + n
	if v > 0:
		chest[String(item)] = v
	else:
		chest.erase(String(item))


static func _add_carried(player: Node, item: StringName, n: int) -> void:
	match item:
		&"balas":
			player.reserve += n
		&"curativo":
			player.bandages += n
		&"kit":
			player.medkits += n


## Estado para o save (só tipos de JSON).
func state() -> Dictionary:
	var docs: Array = []
	for d in docs_read:
		docs.append(String(d))
	var op: Array = []
	for b in opened:
		op.append(String(b))
	return {"docs_read": docs, "no_light_said": no_light_said, "opened": op, "bau": chest.duplicate()}


func apply_state(s: Dictionary) -> void:
	docs_read.clear()
	for d in s.get("docs_read", []):
		docs_read.append(StringName(String(d)))
	no_light_said = bool(s.get("no_light_said", false))
	opened.clear()
	for b in s.get("opened", []):
		opened.append(StringName(String(b)))
	chest.clear()
	var bau: Variant = s.get("bau", {})
	if bau is Dictionary:
		for k in bau:
			if int(bau[k]) > 0:
				chest[String(k)] = int(bau[k])
