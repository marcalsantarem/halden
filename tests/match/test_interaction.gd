extends "res://tests/test_case.gd"
## Interação (T-058) e itens do prólogo (T-061): pontos de "interacoes", efeito (fala,
## documento, lanterna), F sem lanterna, toque no objeto, save e a CAMPANHA começando sem
## lanterna e sem arma.


class Room extends "res://src/match/test_room.gd":
	var items: Array = []

	func infected_list() -> Array:
		return []

	func interactables() -> Array:
		return items

	func checkpoints() -> Array:
		return []

	var world := {}

	func world_state() -> Dictionary:
		return world

	func apply_world_state(s: Dictionary) -> void:
		world = s.duplicate(true)


const Touch := preload("res://src/ui/touch_controls.gd")

var data := CombatData.load_default()
var nodes: Array = []


func _player() -> Player:
	var p := Player.new()
	p._ready()
	p.setup(data)
	nodes.append(p)
	return p


func _room() -> Room:
	var room := Room.new()
	room.hud = null
	var p := _player()
	p.position = Vector2(100, 100)
	p.room = room
	room.player = p
	var tc := TurnController.new()
	tc.animate = false
	tc.setup(room, p, data)
	room.turn = tc
	nodes.append_array([room, tc])
	return room


func _item(d: Dictionary) -> Interactable:
	var it := Interactable.from_dict(d)
	nodes.append(it)
	return it


func _teardown() -> void:
	for n in nodes:
		if is_instance_valid(n):
			n.free()
	nodes.clear()


func test_from_dict() -> void:
	var it := _item({"id": "porta_luvas", "celula": [70, 46], "tipo": "item", "item": "lanterna", "fala": "porta_luvas", "fala_depois": "porta_luvas_vazio"})
	assert_eq(it.id, &"porta_luvas")
	assert_eq(it.kind, &"item")
	assert_eq(it.item, &"lanterna")
	assert_eq(it.position, Vector2(70.5, 46.5) * 16, "centro da célula")
	assert_eq(it.current_line(), "porta_luvas")
	it.used = true
	assert_eq(it.current_line(), "porta_luvas_vazio")
	var r := _room()
	var trail := _item({"id": "trilha", "celula": [0, 0], "tipo": "trilha", "so_dia": true})
	trail.room = r
	assert_false(trail.can_interact(), "so_dia: à noite não")
	r.night = false
	assert_true(trail.can_interact())
	_teardown()


func test_flashlight_item_then_empty() -> void:
	var inter := Interactions.load_file()
	var p := _player()
	p.has_flashlight = false
	p.set_flashlight(false)
	var it := _item({"id": "porta_luvas", "celula": [0, 0], "tipo": "item", "item": "lanterna", "fala": "porta_luvas", "fala_depois": "porta_luvas_vazio"})
	var r := inter.run(it, p)
	assert_true(p.has_flashlight and p.flashlight_on, "pegou e acendeu a lanterna")
	assert_eq(r.lines, inter.lines("porta_luvas"))
	assert_false((r.lines as Array).is_empty())
	p.set_flashlight(false)
	r = inter.run(it, p)
	assert_eq(r.lines, inter.lines("porta_luvas_vazio"), "depois: vazio")
	assert_false(p.flashlight_on, "não mexe mais na lanterna")
	_teardown()


func test_no_flashlight_f_does_nothing_and_speaks_once() -> void:
	var p := _player()
	p.has_flashlight = false
	p.set_flashlight(true)
	assert_false(p.flashlight_on, "sem lanterna não acende")
	var calls := [0]
	p.flashlight_missing.connect(func(): calls[0] += 1)
	p.toggle_flashlight()
	assert_false(p.flashlight_on)
	assert_false(p.flashlight.enabled)
	assert_eq(calls[0], 1, "avisa a sala")
	var inter := Interactions.load_file()
	assert_eq(inter.no_flashlight(), inter.lines("sem_lanterna"), "fala na 1ª vez")
	assert_true(inter.no_flashlight().is_empty(), "depois, nada")
	_teardown()


func test_document_marks_read_once() -> void:
	var inter := Interactions.load_file()
	assert_eq(inter.documents_total(), 4)
	var it := _item({"id": "bilhete", "celula": [0, 0], "tipo": "documento", "documento": "bilhete_caixa"})
	var r := inter.run(it, null)
	assert_eq(r.document, &"bilhete_caixa")
	inter.run(it, null)
	assert_eq(inter.docs_read.size(), 1, "conta uma vez")
	var phone := _item({"id": "telefone", "celula": [0, 0], "tipo": "fala", "fala": "telefone"})
	assert_eq(inter.run(phone, null).lines, inter.lines("telefone"))
	var bed := _item({"id": "cama", "celula": [0, 0], "tipo": "cama", "fala": "cama"})
	assert_eq(inter.run(bed, null).event, &"sleep")
	_teardown()


func test_nearest_one_and_tap() -> void:
	var room := _room()
	var a := _item({"id": "a", "celula": [0, 0]})
	var b := _item({"id": "b", "celula": [0, 0]})
	a.position = Vector2(122, 100)
	b.position = Vector2(100, 108)
	room.items = [a, b]
	assert_eq(room.interactable_near(), b, "o mais perto")
	assert_eq(room.interactable_at(b.position), b, "toque no objeto")
	assert_eq(room.interactable_at(a.position), null, "só o alvo atual")
	assert_eq(room.interactable_at(b.position + Vector2(60, 0)), null, "toque longe")
	room.player.locked = true
	assert_eq(room.interactable_near(), null, "lendo: nada")
	room.player.locked = false
	b.position = Vector2(200, 100)
	a.position = Vector2(200, 100)
	assert_eq(room.interactable_near(), null, "longe")
	assert_eq(Touch.use_reason(false), UiText.t("hint.use_none"))
	assert_eq(UiText.t("hint.use_none"), "NADA PERTO")
	assert_eq(Touch.use_reason(true), "")
	_teardown()


func test_save_keeps_flashlight_and_world() -> void:
	var room := _room()
	var p := room.player
	p.has_flashlight = false
	p.set_flashlight(false)
	room.world = {"docs_read": ["bilhete_caixa"], "used": ["porta_luvas"], "no_light_said": true}
	var snap := SaveState.capture(room)
	assert_eq(snap["player"]["has_flashlight"], false)
	assert_eq(snap["world"]["docs_read"], ["bilhete_caixa"])
	p.has_flashlight = true
	p.set_flashlight(true)
	room.world = {}
	SaveState.apply(room, snap)
	assert_false(p.has_flashlight or p.flashlight_on, "volta sem lanterna")
	assert_eq(room.world.get("used"), ["porta_luvas"])
	var inter := Interactions.load_file()
	inter.apply_state(snap["world"])
	assert_eq(inter.docs_read, [&"bilhete_caixa"] as Array[StringName])
	assert_true(inter.no_light_said)
	_teardown()


func test_prologue_interactions_data() -> void:
	var m := WorldMap.load_file()
	var inter := Interactions.load_file()
	assert_true(m.interactions.size() >= 2, "exemplos em \"interacoes\"")
	var rects := m.solid_rects()
	for d in m.interactions + CampaignWorld.missing_interactions(m):
		var it := Interactable.from_dict(d, m.cell)
		assert_true(Interactable.KINDS.has(it.kind), "tipo de %s" % it.id)
		if it.line_key != "":
			assert_false(inter.lines(it.line_key).is_empty(), "fala %s" % it.line_key)
		if it.line_after != "":
			assert_false(inter.lines(it.line_after).is_empty(), "fala %s" % it.line_after)
		if it.document != &"":
			assert_true(inter.documents.has(String(it.document)), "documento %s" % it.document)
		# Dá para chegar: algum ponto livre (corpo do jogador) ao alcance do USAR.
		var reach := false
		for dx in range(-24, 25, 2):
			for dy in range(-24, 25, 2):
				var q := it.position + Vector2(dx, dy)
				if q.distance_to(it.position) > TestRoom.INTERACT_PX - 1.0:
					continue
				var free := true
				for r: Rect2 in rects:
					if r.grow(Player.RADIUS).has_point(q):
						free = false
						break
				reach = reach or free
		assert_true(reach, "%s alcançável" % it.id)
		it.free()


func test_campaign_starts_without_flashlight_and_weapon() -> void:
	# Fora da árvore: a cena não roda _ready; os passos dela um a um.
	var main: Node = load("res://src/core/campanha.tscn").instantiate()
	var world: CampaignWorld = main.get_node("Campaign")
	world.map = WorldMap.load_file()
	world.add_interactables()
	assert_eq(world.interactable_list().size(), world.map.interactions.size() + CampaignWorld.missing_interactions(world.map).size(), "um ponto por item (e cama/trilha dos marcos)")
	var p := Player.new()
	p._ready()
	p.setup(data, "start_act1")
	nodes.append(p)
	CampaignWorld.start_without_items(p)
	assert_false(p.has_flashlight or p.flashlight_on, "sem lanterna")
	assert_true(p.weapons.is_empty() and p.equipped == &"" and p.mag == 0 and p.reserve == 0, "sem arma")
	world.player = p
	var glove: Interactable = null
	for it in world.interactable_list():
		if it.item == &"lanterna":
			glove = it
	assert_not_null(glove)
	if glove:
		var r := world.run_interaction(glove)
		assert_false((r.lines as Array).is_empty(), "fala do porta-luvas")
		assert_true(p.has_flashlight and p.flashlight_on, "lanterna do porta-luvas")
		assert_eq(world.world_state()["used"], ["porta_luvas"])
		world.apply_world_state({"docs_read": ["aviso_agua"], "used": []})
		assert_false(glove.used)
		assert_eq(world.interactions.docs_read.size(), 1)
	main.free()
	# Sala de teste segue igual.
	var test_p := _player()
	assert_true(test_p.has_flashlight and test_p.flashlight_on and not test_p.weapons.is_empty())
	_teardown()
