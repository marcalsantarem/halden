extends "res://tests/test_case.gd"
## T-071: pé de cabra (item que vira arma branca), "forcar" (sem/com pé de cabra, barulho,
## passagem aberta), contrato de bloqueio (open_objects) e save. Dados de teste próprios; textos
## de data/i18n/floresta_pt_BR.json.

const FOREST_TEXTS := "res://data/i18n/floresta_pt_BR.json"


class Room extends "res://src/match/test_room.gd":
	var opened: Array = []
	var world := {}

	func infected_list() -> Array:
		return []

	func checkpoints() -> Array:
		return []

	func open_passage(id: StringName) -> void:
		opened.append(id)

	func world_state() -> Dictionary:
		return world

	func apply_world_state(s: Dictionary) -> void:
		world = s.duplicate(true)


var data := CombatData.load_default()
var nodes: Array = []


func _player() -> Player:
	var p := Player.new()
	p._ready()
	p.setup(data)
	p.weapons.clear()
	p.equipped = &""  # CAMPANHA: começa sem arma
	nodes.append(p)
	return p


func _room() -> Room:
	var room := Room.new()
	room.hud = null
	var p := _player()
	p.room = room
	room.player = p
	nodes.append(room)
	return room


func _item(d: Dictionary) -> Interactable:
	var it := Interactable.from_dict(d)
	nodes.append(it)
	return it


func _gate() -> Interactable:
	return _item({"id": "cadeado_1", "celula": [3, 4], "tipo": "forcar", "fala_sem": "cadeado_sem_ferramenta", "fala": "forcar_cadeado", "abre": "portao_1"})


func _teardown() -> void:
	for n in nodes:
		if is_instance_valid(n):
			n.free()
	nodes.clear()


func test_from_dict_forcar() -> void:
	var g := _gate()
	assert_eq(g.kind, &"forcar")
	assert_eq(g.line_without, "cadeado_sem_ferramenta")
	assert_eq(g.line_key, "forcar_cadeado")
	assert_eq(g.opens, &"portao_1")
	assert_true(Interactable.KINDS.has(&"forcar"))
	assert_true(g.can_interact())
	g.used = true
	assert_false(g.can_interact(), "aberto: não usa mais")
	_teardown()


func test_pick_crowbar_becomes_weapon() -> void:
	var inter := Interactions.load_file(FOREST_TEXTS)
	var p := _player()
	var it := _item({"id": "pe_de_cabra", "celula": [0, 0], "tipo": "item", "item": "pe_de_cabra", "fala": "pe_de_cabra"})
	var r := inter.run(it, p)
	assert_eq(r.lines, inter.lines("pe_de_cabra"))
	assert_false((r.lines as Array).is_empty(), "chave existe em floresta_pt_BR.json")
	assert_true(p.weapons.has(&"crowbar"), "entra como arma")
	assert_eq(p.equipped, &"crowbar", "sem arma em mãos: já equipa")
	inter.run(it, p)
	assert_eq(p.weapons.count(&"crowbar"), 1, "não duplica")
	assert_true(p.equip(&""), "pode guardar")
	assert_true(p.equip(&"crowbar"), "e equipar de novo")
	assert_true(data.weapons.has("crowbar"), "arma existe em combate_ato1.json")
	_teardown()


func test_pick_keeps_equipped_weapon() -> void:
	var p := _player()
	p.weapons.append(&"pistol")
	p.equip(&"pistol")
	Interactions.give_item(&"pe_de_cabra", p)
	assert_eq(p.equipped, &"pistol", "não troca a arma em mãos")
	_teardown()


func test_force_without_crowbar_speaks_and_retries() -> void:
	var inter := Interactions.load_file(FOREST_TEXTS)
	var room := _room()
	var g := _gate()
	var r := inter.run(g, room.player)
	assert_eq(r.lines, inter.lines("cadeado_sem_ferramenta"))
	assert_false((r.lines as Array).is_empty())
	assert_eq(r.event, &"")
	assert_false(g.used, "continua fechado")
	assert_false(inter.is_open(&"portao_1"))
	assert_true(room.opened.is_empty())
	_teardown()


func test_force_with_crowbar_opens_with_noise() -> void:
	var inter := Interactions.load_file(FOREST_TEXTS)
	var room := _room()
	var p := room.player
	Interactions.give_item(&"pe_de_cabra", p)
	var g := _gate()
	var r := inter.run(g, p)
	assert_eq(r.event, &"force")
	assert_eq(r.opens, &"portao_1")
	assert_eq(r.lines, inter.lines("forcar_cadeado"))
	assert_true(g.used and not g.can_interact())
	assert_true(inter.is_open(&"portao_1"))
	assert_eq(room.opened, [&"portao_1"], "sala abre a passagem")
	assert_true(Interactions.FORCE_NOISE_PX > NoiseEmitter.RUN_STEP_PX and Interactions.FORCE_NOISE_PX < NoiseEmitter.SHOT_PX, "barulho médio")
	r = inter.run(g, p)
	assert_eq(r.event, &"", "segunda vez não abre de novo")
	assert_eq(room.opened.size(), 1)
	_teardown()


func test_open_objects_contract() -> void:
	var objs := [
		{"peca": "arvore", "celula": [1, 1]},
		{"peca": "portao_fechado", "celula": [5, 5], "bloqueio": "portao_1", "peca_aberta": "portao_aberto"},
		{"peca": "tabuas", "celula": [6, 5], "bloqueio": "portao_1"},
		{"peca": "cadeado", "celula": [9, 9], "bloqueio": "outro"},
	]
	assert_eq(Interactions.open_objects(objs, []), objs, "nada aberto: igual")
	var out := Interactions.open_objects(objs, [&"portao_1"])
	assert_eq(out.size(), 3, "sem peca_aberta: some")
	assert_eq(out[1], {"peca": "portao_aberto", "celula": [5, 5]}, "troca pela aberta")
	assert_eq(out[2]["bloqueio"], "outro", "outro bloqueio segue fechado")
	assert_eq(objs[1]["peca"], "portao_fechado", "não mexe na lista original")
	_teardown()


func test_save_keeps_crowbar_and_opened() -> void:
	var inter := Interactions.load_file(FOREST_TEXTS)
	var room := _room()
	var p := room.player
	Interactions.give_item(&"pe_de_cabra", p)
	inter.run(_gate(), p)
	room.world = inter.state()
	var snap := SaveState.capture(room)
	assert_eq(snap["player"]["items"]["weapons"], [&"crowbar"])
	assert_eq(snap["world"]["opened"], ["portao_1"])
	var json: Dictionary = JSON.parse_string(JSON.stringify(snap))
	p.weapons.clear()
	p.equipped = &""
	room.world = {}
	SaveState.apply(room, json)
	assert_true(p.weapons.has(&"crowbar"), "volta com o pé de cabra")
	assert_eq(p.equipped, &"crowbar")
	var inter2 := Interactions.load_file(FOREST_TEXTS)
	inter2.apply_state(room.world)
	assert_true(inter2.is_open(&"portao_1"), "passagem segue aberta")
	_teardown()


## T-080 (I5): pegado o pé de cabra (item com "abre"), a bancada vazia não oferece mais USAR;
## o porta-luvas (item sem "abre") segue usável com a "fala_depois".
func test_single_use_item_stops_being_usable() -> void:
	var f := FileAccess.open("res://data/mundo/manutencao.json", FileAccess.READ)
	var m: Dictionary = JSON.parse_string(f.get_as_text())
	var bench: Dictionary = {}
	for d in m["interacoes"]:
		if String(d["id"]) == "pe_de_cabra":
			bench = d
	assert_eq(String(bench.get("abre", "")), "pe_de_cabra_bancada", "bancada abre o bloqueio da peça")
	var it := _item(bench)
	assert_true(it.can_interact())
	Interactions.load_file(FOREST_TEXTS).run(it, _player())
	assert_false(it.can_interact(), "pegou: sem E USAR nem fala repetida")
	var glove := _item({"id": "porta_luvas", "celula": [0, 0], "tipo": "item", "item": "lanterna", "fala": "porta_luvas", "fala_depois": "porta_luvas_vazio"})
	glove.used = true
	assert_true(glove.can_interact(), "porta-luvas segue usável (fala_depois)")
	_teardown()
