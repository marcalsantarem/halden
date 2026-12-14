class_name InventoryUi
extends RefCounted
## Telas de inventário, baú e mapa (T-101, decisão 56): estado da tela aberta, linhas e ações.
## A GameUi guarda um destes (screens) e a ScreensView desenha e trata a entrada. Só lê estado e
## chama APIs públicas: Player (equip, use_item), Interactions do mundo (docs_read, chest_store,
## chest_take, chest_carried, chest_count) e a sala (map_id, map_states, map, player).
## Inventário: armas (EQUIPAR), balas, curativo e kit (USAR), lanterna e DOCUMENTOS n/total (LER
## abre a lista dos já pegos; cada um abre na tela de leitura). Baú: MOCHILA e BAÚ lado a lado;
## escolher um item leva para o outro lado (contrato em interactions.gd). Mapa: planta dos mapas
## já visitados (MapPlan), o atual primeiro, com a posição do jogador.

enum Screen { NONE, INVENTORY, CHEST, MAP }

const ROW_H := 18
const PAD := 8
const HEAD_H := 24  # título e FECHAR
const FOOT_H := 14  # dica e aviso embaixo
const CLOSE_BTN := Vector2(46, 18)
const ACT_W := 58
const ARROW_BTN := Vector2(26, 18)
const NOTE_S := 1.6

## Rótulo do item do baú.
const CHEST_LABELS := {&"pistola": "weapon.pistol", &"pe_de_cabra": "weapon.crowbar", &"faca": "weapon.knife",
	&"balas": "inv.ammo", &"curativo": "inv.bandage", &"kit": "inv.medkit"}

var ui: Node = null  # GameUi
var screen := Screen.NONE
var docs_open := false  # inventário: lista de documentos aberta
var sel := 0
var scroll := 0
var col := 0  # baú: 0 = mochila, 1 = baú
var maps: Array[String] = []  # mapas visitados (o atual primeiro)
var map_index := 0
var note := ""
var note_t := 0.0


func is_open() -> bool:
	return screen != Screen.NONE


func tick(delta: float) -> void:
	note_t = maxf(0.0, note_t - delta)


func say(text: String) -> void:
	note = text
	note_t = NOTE_S


func open(s: Screen) -> void:
	screen = s
	docs_open = false
	sel = 0
	scroll = 0
	col = 0
	note_t = 0.0
	if s == Screen.MAP:
		maps = visited_maps()
		map_index = 0
	if s == Screen.CHEST and chest_rows(0).is_empty():
		col = 1


func close() -> void:
	screen = Screen.NONE
	docs_open = false


# --- Fontes (sala, jogador) ---

func _room() -> Object:
	return ui.room if ui != null and ui.is_bound() else null


func _player() -> Node:
	return ui.player if ui != null and ui.is_bound() else null


## Interactions do mundo (CAMPANHA); nulo na sala de teste.
func interactions() -> Interactions:
	var r := _room()
	if r != null and "interactions" in r and r.interactions is Interactions:
		return r.interactions
	return null


## Mapa atual da sala ("" sem mapa: sala de teste).
func current_map() -> String:
	var r := _room()
	return String(r.map_id()) if r != null and r.has_method(&"map_id") else ""


## Mapas já visitados: o atual primeiro, depois os do save (world.mapas) na ordem em que entraram.
func visited_maps() -> Array[String]:
	var out: Array[String] = []
	var cur := current_map()
	if cur != "":
		out.append(cur)
	var r := _room()
	if r != null and "map_states" in r and r.map_states is Dictionary:
		for k in r.map_states:
			if not out.has(String(k)):
				out.append(String(k))
	return out


func has_map() -> bool:
	return current_map() != ""


# --- Inventário ---

## Linhas do inventário: {kind, item, label, count, action, ok, why}. action: &"equip", &"use",
## &"read" ou &"" (só mostra). ok = a ação vale agora; why = motivo quando não vale.
func rows() -> Array:
	var p := _player()
	if p == null:
		return []
	if docs_open:
		return doc_rows()
	var out: Array = []
	for w: StringName in p.weapons:
		var held: bool = p.equipped == w
		var count := "%d/%d" % [p.mag, p.mag_capacity] if LoadoutUi.shows_ammo(w) else ""
		out.append(_row(&"weapon", w, LoadoutUi.weapon_name(w), count, &"equip", not held,
				UiText.t("inv.in_hand") if held else ""))
	if p.reserve > 0 or p.weapons.has(&"pistol"):
		out.append(_row(&"ammo", &"balas", UiText.t("inv.ammo"), "X%d" % p.reserve))
	for it: StringName in LoadoutUi.HEALS:
		var n: int = p.item_count(it)
		if n <= 0:
			continue
		var can: bool = p.usable_heals().has(it)
		out.append(_row(&"heal", it, UiText.t("inv.%s" % it) + " +%d" % int(p.heal_amounts.get(it, 0)), "X%d" % n,
				&"use", can, "" if can else UiText.t("inv.full_hp")))
	if p.has_flashlight:
		out.append(_row(&"light", &"lanterna", UiText.t("inv.flashlight"), UiText.t("inv.on") if p.flashlight_on else UiText.t("inv.off")))
	var nd := docs_read().size()
	out.append(_row(&"docs", &"", UiText.t("inv.documents"), "%d/%d" % [nd, docs_total()], &"read", nd > 0,
			"" if nd > 0 else UiText.t("inv.no_docs")))
	return out


static func _row(kind: StringName, item: StringName, label: String, count := "", action: StringName = &"", ok := false, why := "") -> Dictionary:
	return {kind = kind, item = item, label = label, count = count, action = action, ok = ok, why = why}


## Documentos já pegos, na ordem em que foram lidos.
func docs_read() -> Array[StringName]:
	var it := interactions()
	var out: Array[StringName] = []
	if it != null:
		out.assign(it.docs_read)
	return out


func docs_total() -> int:
	return maxi(int(ui.reading.docs_total) if ui != null else 0, docs_read().size())


func doc_rows() -> Array:
	var all := ReadingState.load_docs()
	var out: Array = []
	for id in docs_read():
		var d: Variant = all.get(String(id))
		var title := ReadingState.clean(String(d.get("titulo", id))) if d is Dictionary else String(id)
		out.append(_row(&"doc", id, title, "", &"read", true))
	return out


## Ação da linha i (EQUIPAR/USAR/LER). Retorna se fez algo.
func activate(i: int) -> bool:
	var rs := rows()
	if i < 0 or i >= rs.size():
		return false
	var r: Dictionary = rs[i]
	sel = i
	if r.action == &"" :
		return false
	if not r.ok:
		if r.why != "":
			say(r.why)
		return false
	var p := _player()
	match r.kind:
		&"weapon":
			if p.equip(r.item):
				say(UiText.t("inv.equipped", {w = r.label}))
				return true
		&"heal":
			var n: int = p.use_item(r.item)
			if n > 0:
				say(LoadoutUi.heal_popup(n))
				return true
		&"docs":
			docs_open = true
			sel = 0
			scroll = 0
			return true
		&"doc":
			ui.show_document(r.item)
			return true
	return false


## Esc/voltar: da lista de documentos volta aos itens; senão fecha.
func back() -> void:
	if screen == Screen.INVENTORY and docs_open:
		docs_open = false
		sel = 0
		scroll = 0
	else:
		ui.close_screen()


# --- Baú ---

## Linhas de uma coluna do baú (0 = mochila, 1 = baú): {item, label, count}.
func chest_rows(c: int) -> Array:
	var it := interactions()
	var p := _player()
	var out: Array = []
	if it == null or p == null:
		return out
	for item: StringName in Interactions.CHEST_ITEMS:
		var n := Interactions.chest_carried(p, item) if c == 0 else it.chest_count(item)
		if n <= 0:
			continue
		var count := "" if Interactions.CHEST_WEAPONS.has(item) else "X%d" % n
		out.append({item = item, label = chest_label(item), count = count})
	return out


static func chest_label(item: StringName) -> String:
	return UiText.t(String(CHEST_LABELS.get(item, String(item))))


## Leva o item da linha i da coluna c para o outro lado. Retorna quantos foram.
func chest_move(c: int, i: int) -> int:
	var rs := chest_rows(c)
	if i < 0 or i >= rs.size():
		return 0
	col = c
	var item: StringName = rs[i].item
	var it := interactions()
	var n := it.chest_store(_player(), item) if c == 0 else it.chest_take(_player(), item)
	if n > 0:
		say(UiText.t("chest.stored" if c == 0 else "chest.taken", {i = chest_label(item)}))
	else:
		say(UiText.t("chest.cant"))
	sel = clampi(i, 0, maxi(0, chest_rows(c).size() - 1))
	return n


# --- Mapa ---

func shown_map() -> String:
	return maps[map_index] if map_index >= 0 and map_index < maps.size() else ""


func cycle_map(step: int) -> void:
	if maps.size() > 1:
		map_index = posmod(map_index + step, maps.size())


## Nome do mapa ("mapname.<id>" em ui_pt_BR.json; sem a chave, o id).
static func map_name(id: String) -> String:
	var key := "mapname." + id
	var s := UiText.t(key)
	return id.to_upper().replace("_", " ") if s == key else s


## Posição do jogador em células (só no mapa atual); null fora dele.
func player_cell() -> Variant:
	var r := _room()
	var p := _player()
	if r == null or p == null or shown_map() != current_map() or not ("map" in r) or r.map == null:
		return null
	var pos: Vector2 = p.global_position if p.is_inside_tree() else p.position
	return pos / float(r.map.cell)


# --- Seleção (teclado) ---

func row_count() -> int:
	match screen:
		Screen.INVENTORY:
			return rows().size()
		Screen.CHEST:
			return chest_rows(col).size()
	return 0


func move_sel(step: int, visible: int) -> void:
	var n := row_count()
	sel = clampi(sel + step, 0, maxi(0, n - 1))
	keep_visible(visible)


func set_col(c: int) -> void:
	col = clampi(c, 0, 1)
	sel = clampi(sel, 0, maxi(0, chest_rows(col).size() - 1))
	scroll = 0


func keep_visible(visible: int) -> void:
	visible = maxi(1, visible)
	if sel < scroll:
		scroll = sel
	elif sel >= scroll + visible:
		scroll = sel - visible + 1
	scroll = clampi(scroll, 0, maxi(0, row_count() - visible))


func scroll_by(step: int, visible: int) -> void:
	scroll = clampi(scroll + step, 0, maxi(0, row_count() - maxi(1, visible)))


# --- Medidas (estáticas, para os testes) ---

static func panel_rect(size: Vector2, safe := Vector4.ZERO) -> Rect2:
	var l := safe.x + PAD
	var t := safe.y + PAD
	return Rect2(l, t, size.x - safe.z - PAD - l, size.y - safe.w - PAD - t)


static func close_rect(size: Vector2, safe := Vector4.ZERO) -> Rect2:
	var p := panel_rect(size, safe)
	return Rect2(p.end.x - 4 - CLOSE_BTN.x, p.position.y + 3, CLOSE_BTN.x, CLOSE_BTN.y)


## Área das linhas de uma coluna (cols colunas lado a lado).
static func list_rect(size: Vector2, safe := Vector4.ZERO, c := 0, cols := 1) -> Rect2:
	var p := panel_rect(size, safe)
	var top := p.position.y + HEAD_H + (10 if cols > 1 else 0)
	var w := (p.size.x - 8 - (cols - 1) * 8) / cols
	return Rect2(p.position.x + 4 + c * (w + 8), top, w, p.end.y - FOOT_H - top)


static func visible_rows(size: Vector2, safe := Vector4.ZERO, cols := 1) -> int:
	return maxi(1, int(list_rect(size, safe, 0, cols).size.y / ROW_H))


## Linha k da lista (k = índice - rolagem).
static func row_rect(list: Rect2, k: int) -> Rect2:
	return Rect2(list.position.x, list.position.y + k * ROW_H, list.size.x, ROW_H - 2)


## Botão da ação dentro da linha (lado direito).
static func action_rect(row: Rect2) -> Rect2:
	return Rect2(row.end.x - ACT_W - 1, row.position.y + 1, ACT_W, row.size.y - 2)


## Setas de troca de mapa (< e >), ao lado do título.
static func arrow_rects(size: Vector2, safe := Vector4.ZERO) -> Dictionary:
	var p := panel_rect(size, safe)
	var y := p.position.y + 3
	return {-1: Rect2(p.position.x + 4, y, ARROW_BTN.x, ARROW_BTN.y),
		1: Rect2(close_rect(size, safe).position.x - 4 - ARROW_BTN.x, y, ARROW_BTN.x, ARROW_BTN.y)}


## Área da planta do mapa.
static func map_rect(size: Vector2, safe := Vector4.ZERO) -> Rect2:
	var p := panel_rect(size, safe)
	return Rect2(p.position.x + 4, p.position.y + HEAD_H, p.size.x - 8, p.size.y - HEAD_H - FOOT_H)
