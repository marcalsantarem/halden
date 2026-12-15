extends "res://tests/test_case.gd"
## Inventário, baú e mapa (T-101): contrato do baú nas Interactions, telas da GameUi, entrada
## da ScreensView e planta do mapa (MapPlan).

const View := preload("res://src/ui/screens_view.gd")
const Touch := preload("res://src/ui/touch_controls.gd")
const SIZE := Vector2(384, 216)


## Sala dublê da CAMPANHA: turno, jogador, Interactions, mapa atual e mapas visitados.
class FakeRoom extends RefCounted:
	signal interacted(obj: Node, result: Dictionary)
	var turn: TurnController
	var player: Player
	var interactions := Interactions.load_file()
	var map_states := {}
	var map: WorldMap = null
	var current := "ruas"

	func map_id() -> String:
		return current

	func has_los(_a: Vector2, _b: Vector2) -> bool:
		return true

	func is_lit(_p: Vector2) -> bool:
		return true

	func player_lit() -> bool:
		return true

	func infected_list() -> Array:
		return []

	func set_frozen(_f: bool) -> void:
		pass


var data := CombatData.load_default()
var room: FakeRoom
var ui: GameUi
var nodes: Array = []


func _setup() -> void:
	room = FakeRoom.new()
	var p := Player.new()
	p._ready()
	p.setup(data)  # sala de teste: pistola e faca, curativos e kit
	room.player = p
	var tc := TurnController.new()
	tc.animate = false
	tc.setup(room, p, data)
	room.turn = tc
	ui = GameUi.new()
	ui.bind(room)
	nodes.append_array([p, tc, ui])


func _teardown() -> void:
	for n in nodes:
		if is_instance_valid(n):
			n.free()
	nodes.clear()


func _view() -> Control:
	var v: Control = View.new()
	v.ui = ui
	nodes.append(v)
	return v


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	return e


func _row(kind: StringName, item: StringName = &"") -> int:
	var rs := ui.screens.rows()
	for i in rs.size():
		if rs[i].kind == kind and (item == &"" or rs[i].item == item):
			return i
	return -1


# --- Contrato do baú (Interactions) ---

func test_chest_interaction_opens_without_using() -> void:
	var it := Interactions.load_file()
	var obj := Interactable.from_dict({"id": "bau_igreja", "celula": [3, 4], "tipo": "bau"})
	assert_eq(obj.kind, &"bau")
	assert_true(Interactable.KINDS.has(&"bau"))
	var r := it.run(obj, null)
	assert_eq(r.event, Interactions.EVENT_CHEST, "abre a tela do baú")
	assert_false(obj.used, "baú não vira usado")
	assert_true((r.lines as Array).is_empty())
	obj.free()


func test_chest_store_and_take() -> void:
	var it := Interactions.load_file()
	var p := Player.new()
	p._ready()
	p.setup(data)
	p.equipped = &"pistol"
	p.reserve = 12
	p.bandages = 2
	assert_eq(it.chest_store(p, &"pistola"), 1)
	assert_false(p.weapons.has(&"pistol"), "pistola saiu da mochila")
	assert_eq(p.equipped, &"", "a arma em mãos foi guardada")
	assert_eq(it.chest_store(p, &"pistola"), 0, "não tem outra")
	assert_eq(it.chest_store(p, &"balas"), 12, "balas: todas de uma vez")
	assert_eq(p.reserve, 0)
	assert_eq(it.chest_store(p, &"curativo"), 1, "curativo: 1 por vez")
	assert_eq(p.bandages, 1)
	assert_eq(it.chest, {"pistola": 1, "balas": 12, "curativo": 1})
	assert_eq(it.chest_store(p, &"lanterna"), 0, "lanterna não vai para o baú")
	assert_eq(it.chest_take(p, &"pistola"), 1)
	assert_eq(p.equipped, &"pistol", "sem arma: a retirada vai para a mão")
	assert_eq(it.chest_take(p, &"balas"), 12)
	assert_eq(p.reserve, 12)
	assert_eq(it.chest, {"curativo": 1})
	assert_eq(it.chest_take(p, &"kit"), 0, "baú sem kit")
	p.free()


func test_chest_goes_in_save() -> void:
	var it := Interactions.load_file()
	it.chest = {"curativo": 2, "balas": 6}
	var s: Dictionary = JSON.parse_string(JSON.stringify(it.state()))  # como no arquivo
	var back := Interactions.load_file()
	back.apply_state(s)
	assert_eq(back.chest_count(&"curativo"), 2)
	assert_eq(back.chest_count(&"balas"), 6)
	back.apply_state({})
	assert_true(back.chest.is_empty(), "save sem baú: vazio")


# --- Inventário ---

func test_inventory_rows_and_actions() -> void:
	_setup()
	var p := room.player
	assert_true(ui.open_inventory())
	assert_true(ui.is_reading(), "tela aberta trava o jogo como a leitura")
	var pistol := _row(&"weapon", &"pistol")
	var knife := _row(&"weapon", &"knife")
	assert_true(pistol >= 0 and knife >= 0, "armas")
	assert_false(ui.screens.rows()[pistol].ok, "pistola já em mãos")
	assert_eq(ui.screens.rows()[pistol].why, UiText.t("inv.in_hand"))
	assert_true(_row(&"ammo") >= 0, "balas")
	var band := _row(&"heal", &"bandage")
	assert_false(ui.screens.rows()[band].ok, "vida cheia: curativo apagado")
	assert_false(ui.screens.activate(band))
	assert_eq(ui.screens.note, UiText.t("inv.full_hp"))
	assert_true(ui.screens.activate(knife), "EQUIPAR")
	assert_eq(p.equipped, &"knife")
	p.hp = 40
	var n := p.bandages
	assert_true(ui.screens.activate(_row(&"heal", &"bandage")), "USAR curativo")
	assert_eq(p.bandages, n - 1)
	assert_true(p.hp > 40)
	assert_true(_row(&"docs") >= 0, "linha de documentos sempre")
	ui.close_screen()
	assert_false(ui.is_reading())
	_teardown()


func test_inventory_not_in_fight_or_reading() -> void:
	_setup()
	ui.show_dialogue(["Oi."] as Array[String])
	assert_false(ui.open_inventory(), "lendo: não abre")
	ui.reading.close()
	room.player.hp = 0
	assert_false(ui.open_inventory(), "morto: não abre")
	room.player.hp = 100
	room.player.locked = true
	assert_false(ui.open_inventory(), "jogador travado (fade/evento): não abre")
	room.player.locked = false
	assert_true(ui.open_inventory())
	assert_false(ui.open_map(), "já há tela aberta")
	_teardown()


func test_documents_list_reads_and_returns() -> void:
	_setup()
	room.interactions.mark_read(&"bilhete_caixa")
	room.interactions.mark_read(&"aviso_bairro")
	ui.set_documents_read(2, 16)
	ui.open_inventory()
	var docs := _row(&"docs")
	assert_eq(ui.screens.rows()[docs].count, "2/24", "contador n/total da campanha (centro T-134)")
	assert_true(ui.screens.activate(docs))
	assert_true(ui.screens.docs_open)
	var rs := ui.screens.rows()
	assert_eq(rs.size(), 2)
	assert_eq(rs[0].label, "BILHETE NO CAIXA")
	assert_true(ui.screens.activate(1), "LER")
	assert_eq(ui.reading.mode, ReadingState.Mode.DOCUMENT, "documento de outro mapa abre pelo id")
	assert_eq(ui.reading.doc_id, &"aviso_bairro")
	ui.close_document()
	assert_true(ui.screens.is_open(), "fechar o documento volta à lista")
	ui.screens.back()
	assert_false(ui.screens.docs_open, "Esc volta aos itens")
	ui.screens.back()
	assert_false(ui.screens.is_open(), "Esc de novo fecha")
	_teardown()


func test_no_docs_row_is_dim() -> void:
	_setup()
	ui.open_inventory()
	var docs := _row(&"docs")
	assert_false(ui.screens.rows()[docs].ok)
	assert_false(ui.screens.activate(docs))
	assert_false(ui.screens.docs_open)
	_teardown()


# --- Baú na GameUi ---

func test_chest_screen_from_interaction() -> void:
	_setup()
	var obj := Interactable.from_dict({"id": "bau_igreja", "celula": [0, 0], "tipo": "bau"})
	nodes.append(obj)
	room.interacted.emit(obj, room.interactions.run(obj, room.player))
	assert_eq(ui.screens.screen, InventoryUi.Screen.CHEST, "interação \"bau\" abre o baú")
	var bag := ui.screens.chest_rows(0)
	var items := bag.map(func(r): return r.item)
	assert_true(items.has(&"pistola") and items.has(&"faca") and items.has(&"curativo"), str(items))
	assert_true(ui.screens.chest_rows(1).is_empty(), "baú vazio")
	var i := items.find(&"curativo")
	var n := room.player.bandages
	assert_eq(ui.screens.chest_move(0, i), 1)
	assert_eq(room.player.bandages, n - 1)
	assert_eq(ui.screens.chest_rows(1)[0].item, &"curativo")
	assert_eq(ui.screens.chest_move(1, 0), 1, "retira")
	assert_eq(room.player.bandages, n)
	_teardown()


func test_chest_view_keys_and_taps() -> void:
	_setup()
	var v := _view()
	ui.open_chest()
	v.handle(_key(KEY_ENTER))  # 1ª linha da mochila (pistola) vai para o baú
	assert_false(room.player.weapons.has(&"pistol"))
	assert_eq(room.interactions.chest_count(&"pistola"), 1)
	v.handle(_key(KEY_D))
	assert_eq(ui.screens.col, 1, "D: lado do baú")
	var row := InventoryUi.row_rect(InventoryUi.list_rect(SIZE, ui.safe, 1, 2), 0)
	assert_true(v.tap(row.get_center()), "toque na linha do baú retira")
	assert_true(room.player.weapons.has(&"pistol"))
	v.handle(_key(KEY_ESCAPE))
	assert_false(ui.screens.is_open(), "Esc fecha")
	_teardown()


# --- Entrada da tela ---

func test_view_keys_toggle_and_close() -> void:
	_setup()
	var v := _view()
	ui.open_inventory()
	v.handle(_key(KEY_M))
	assert_eq(ui.screens.screen, InventoryUi.Screen.MAP, "M no inventário vai ao mapa")
	v.handle(_key(KEY_I))
	assert_eq(ui.screens.screen, InventoryUi.Screen.INVENTORY, "I no mapa volta ao inventário")
	v.handle(_key(KEY_S))
	assert_eq(ui.screens.sel, 1, "S desce")
	v.handle(_key(KEY_I))
	assert_false(ui.screens.is_open(), "I fecha")
	_teardown()


func test_view_tap_action_and_close() -> void:
	_setup()
	var v := _view()
	ui.open_inventory()
	var knife := _row(&"weapon", &"knife")
	var row := InventoryUi.row_rect(InventoryUi.list_rect(SIZE, ui.safe), knife)
	v.tap(row.position + Vector2(6, 6))
	assert_eq(ui.screens.sel, knife, "toque na linha escolhe")
	assert_eq(room.player.equipped, &"pistol", "sem usar")
	v.tap(InventoryUi.action_rect(row).get_center())
	assert_eq(room.player.equipped, &"knife", "toque no botão EQUIPAR")
	v.tap(InventoryUi.close_rect(SIZE, ui.safe).get_center())
	assert_false(ui.screens.is_open(), "FECHAR")
	_teardown()


func test_layout_fits_screen() -> void:
	for safe in [Vector4.ZERO, Vector4(24, 0, 24, 8)]:
		var panel := InventoryUi.panel_rect(SIZE, safe)
		assert_true(Rect2(Vector2.ZERO, SIZE).encloses(panel))
		assert_true(panel.encloses(InventoryUi.close_rect(SIZE, safe)))
		assert_true(InventoryUi.visible_rows(SIZE, safe) >= 7, "7 linhas cabem")
		var l0 := InventoryUi.list_rect(SIZE, safe, 0, 2)
		var l1 := InventoryUi.list_rect(SIZE, safe, 1, 2)
		assert_false(l0.intersects(l1), "colunas do baú separadas")
		assert_true(InventoryUi.close_rect(SIZE, safe).size.y >= 18, "FECHAR dá para tocar")


func test_touch_buttons_under_menu() -> void:
	var r: Dictionary = Touch.screen_button_rects(SIZE)
	var menu := SimpleCombat.menu_button_rect(SIZE)
	var explore := CombatUiLogic.button_rects(SIZE, Vector4.ZERO, true)
	for id in [&"inventory", &"map"]:
		var b: Rect2 = r[id]
		assert_true(Rect2(Vector2.ZERO, SIZE).encloses(b), String(id))
		assert_false(b.intersects(menu), "não cobre o MENU")
		for e in explore:
			assert_false(b.intersects(explore[e]), "não cobre " + String(e))
	assert_false((r[&"inventory"] as Rect2).intersects(r[&"map"]))


# --- Mapa ---

func test_map_lists_visited_current_first() -> void:
	_setup()
	room.map_states = {"prologo": {}, "ruas": {}, "casa_aldin": {}}
	assert_true(ui.open_map())
	assert_eq(ui.screens.maps, ["ruas", "prologo", "casa_aldin"] as Array[String])
	assert_eq(ui.screens.shown_map(), "ruas")
	ui.screens.cycle_map(-1)
	assert_eq(ui.screens.shown_map(), "casa_aldin", "volta pelo fim")
	assert_eq(InventoryUi.map_name("ruas"), "BAIRRO VALE NORTE")
	assert_eq(InventoryUi.map_name("lugar_novo"), "LUGAR NOVO", "sem nome: o id")
	_teardown()


func test_map_needs_a_map() -> void:
	_setup()
	room.current = ""
	assert_false(ui.can_open_map(), "sala de teste: sem mapa")
	assert_false(ui.open_map())
	_teardown()


func test_map_plan_from_json() -> void:
	var plan := MapPlan.for_map("ruas")
	assert_not_null(plan)
	assert_eq(plan.size, Vector2i(136, 88))
	assert_true(_near(plan.color_at(Vector2i(8, 15)), MapPlan.BUILDING), "dentro da casa Aldin")
	assert_true(plan.color_at(Vector2i(4, 12)).get_luminance() > 0.5, "contorno/parede do prédio claro")
	var names := plan.labels.map(func(l): return l.text)
	assert_true(names.has("Rua das Tílias"), str(names))
	assert_true(names.has("Igreja da Colina"), "placa até o travessão")
	assert_false(plan.doors.is_empty(), "portas das casas")
	assert_eq(MapPlan.floor_color("chao_asfalto_a"), MapPlan.ROAD)
	assert_eq(MapPlan.floor_color("chao_grama_b"), MapPlan.GRASS)
	assert_eq(MapPlan.floor_color("chao_assoalho"), MapPlan.INSIDE)
	assert_eq(MapPlan.for_map("nao_existe"), null)


static func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.01 and absf(a.g - b.g) < 0.01 and absf(a.b - b.b) < 0.01


func test_map_plan_fits_area() -> void:
	var area := InventoryUi.map_rect(SIZE)
	for id in ["ruas", "casa_aldin", "floresta"]:
		var plan := MapPlan.for_map(id)
		var f := MapPlan.fit(plan.size, area)
		var s: float = f.scale
		var corners := [Vector2(0, 0), Vector2(plan.size.x, 0), Vector2(0, plan.size.y), Vector2(plan.size)]
		for c in corners:
			assert_true(area.grow(1).has_point(MapPlan.project(c, s, f.origin)), "%s: canto %s dentro" % [id, c])
	assert_true(MapPlan.fit(Vector2i(14, 11), area).scale > 4.0, "interior pequeno fica grande")


func test_player_marker_only_on_current_map() -> void:
	_setup()
	room.map = WorldMap.new()
	room.map.cell = 16.0
	room.player.position = Vector2(160, 80)
	room.map_states = {"prologo": {}}
	ui.open_map()
	assert_eq(ui.screens.player_cell(), Vector2(10, 5))
	ui.screens.cycle_map(1)
	assert_eq(ui.screens.player_cell(), null, "outro mapa: sem o jogador")
	_teardown()
