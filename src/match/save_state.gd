class_name SaveState
extends RefCounted
## Retrato do estado da sala para checkpoint (decisão 22). Só tipos de JSON (vetores
## como [x, y]), para gravar em arquivo depois sem mudar a estrutura.
## Jogador: vida, munição (tambor e reserva), itens, lanterna (tem/acesa) e posição.
## Mundo (T-061): o que a sala devolver em world_state() (CAMPANHA: documentos lidos e
## interações usadas), restaurado por apply_world_state().
## T-071: pé de cabra vai em "weapons"/"equipped" (ITEM_PROPS); passagens forçadas em
## world["opened"] (Interactions.state()).
## Infectados: os vivos no momento (mortos ficam mortos), com posição e vida; ao
## restaurar voltam calmos (o estado da IA não é guardado; ferido volta sentado, T-085).
## Retrato sem "infected" (viagem da CAMPANHA: é de outro mapa) não mexe nos infectados.

const VERSION := 1
const PLAYER_PROPS := ["hp", "max_hp", "mag", "reserve", "has_flashlight", "flashlight_on", "dir8"]
## Itens: os campos que existirem no jogador (o inventário é do AG04 e pode crescer).
const ITEM_PROPS := ["bandages", "medkits", "weapons", "equipped", "inventory", "items", "keys"]


static func capture(room: Node, checkpoint_id: StringName = &"") -> Dictionary:
	var p: Node2D = room.player
	var pl := {"pos": vec(p.global_position if p.is_inside_tree() else p.position)}
	for k in PLAYER_PROPS:
		if k in p:
			pl[k] = _plain(p.get(k))
	var items := {}
	for k in ITEM_PROPS:
		if k in p and p.get(k) != null:
			items[k] = _plain(p.get(k))
	pl["items"] = items
	var inf: Array = []
	for e in room.infected_list():
		if not is_instance_valid(e) or e.hp <= 0:
			continue
		inf.append({
			"id": String(e.name),
			"kind": String(e.kind),
			"pos": vec(e.global_position if e.is_inside_tree() else e.position),
			"home": vec(e.home),
			"hp": e.hp,
			"max_hp": e.max_hp,
		})
	var reached: Array = []
	for c in room.checkpoints():
		if c.reached or c.get_id() == checkpoint_id:
			reached.append(String(c.get_id()))
	var snap := {"version": VERSION, "checkpoint": String(checkpoint_id), "player": pl, "infected": inf, "reached": reached}
	if room.has_method(&"world_state"):
		snap["world"] = _plain(room.world_state())
	return snap


## Restaura o retrato na sala. Infectados vivos fora do retrato somem; os do retrato que
## morreram depois voltam (room.respawn_infected).
static func apply(room: Node, snap: Dictionary) -> void:
	var p: Node2D = room.player
	var pl: Dictionary = snap.get("player", {})
	for k in PLAYER_PROPS:
		if pl.has(k) and k in p:
			p.set(k, _typed(p.get(k), pl[k]))
	for k in pl.get("items", {}):
		if k in p:
			p.set(k, _typed(p.get(k), pl["items"][k]))
	_set_pos(p, to_vec(pl.get("pos", [0, 0])))
	p.velocity = Vector2.ZERO
	p.running = false
	p.in_turn = false
	p.aimed = false
	p.grabbed_by = null
	p.set_flashlight(p.flashlight_on)
	_revive(p)

	if snap.has("infected"):
		_apply_infected(room, snap["infected"])
	var reached: Array = snap.get("reached", [])
	for c in room.checkpoints():
		c.reached = reached.has(String(c.get_id()))
	if snap.has("world") and room.has_method(&"apply_world_state"):
		room.apply_world_state(snap["world"])


static func _apply_infected(room: Node, list: Array) -> void:
	var saved := {}
	for info in list:
		saved[String(info["id"])] = info
	var alive := {}
	for e in room.infected_list():
		if not is_instance_valid(e):
			continue
		var key := String(e.name)
		if not saved.has(key) or alive.has(key):
			e.knock_down(false)  # morto no retrato: continua morto (sem animação)
			continue
		alive[key] = e
	for key in saved:
		var info: Dictionary = saved[key]
		var e: Node2D = alive.get(key)
		if e == null:
			e = room.respawn_infected(info)
		if e == null:
			continue
		_set_pos(e, to_vec(info["pos"]))
		_calm(e, info)


static func _calm(e: Node2D, info: Dictionary) -> void:
	e.home = to_vec(info.get("home", info["pos"]))
	e.target_point = e.home
	e.max_hp = int(info.get("max_hp", e.max_hp))
	e.hp = int(info.get("hp", e.max_hp))
	e.velocity = Vector2.ZERO
	e.in_turn = false
	e.in_encounter = false
	e.stunned = 0
	e.turn_round = 0
	e.last_action = &""
	e.screamed = false
	e.shot_by_player = false
	e.lost_track = false
	if e.has_method(&"reset_state"):
		e.reset_state()
	else:
		e.state = Infected.State.IDLE if e.kind == &"runner" else Infected.State.WANDER
	e._timer = 0.0
	e._lose_t = 0.0
	e._blind_t = 0.0


## Desfaz a queda da morte.
static func _revive(p: Node2D) -> void:
	p.fallen = false
	p.action_anim = ""
	if p.sprite:
		p.sprite.rotation = 0.0
		p.sprite.self_modulate = Color.WHITE
		p.sprite.speed_scale = 1.0
		SpriteSheet.play_anim(p.sprite, "idle", p.dir8, true)
	p.queue_redraw()


static func _set_pos(n: Node2D, v: Vector2) -> void:
	if n.is_inside_tree():
		n.global_position = v
	else:
		n.position = v


# --- Arquivo (T-062: save manual ao dormir) ---

## Grava o retrato em JSON. Retorna se gravou.
static func write_file(path: String, snap: Dictionary) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("Save: não gravou %s (%d)" % [path, FileAccess.get_open_error()])
		return false
	f.store_string(JSON.stringify(snap))
	f.close()
	return true


## Lê o retrato; vazio se não existe, é inválido ou de outra versão.
static func read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary) or int(parsed.get("version", -1)) != VERSION:
		return {}
	return parsed


static func delete_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


static func vec(v: Vector2) -> Array:
	return [v.x, v.y]


static func to_vec(a: Variant) -> Vector2:
	return Vector2(float(a[0]), float(a[1])) if a is Array else a


## Valores de JSON: StringName vira String; coleções são copiadas.
static func _plain(v: Variant) -> Variant:
	if v is StringName:
		return String(v)
	if v is Array or v is Dictionary:
		return v.duplicate(true)
	return v


## Volta ao tipo do campo atual (int/StringName/coleção).
static func _typed(current: Variant, v: Variant) -> Variant:
	if current is int:
		return int(v)
	if current is float:
		return float(v)
	if current is StringName:
		return StringName(v)
	if current is Array and v is Array:
		var a: Array = current.duplicate()  # mantém o tipo do array
		a.assign(v.duplicate(true))
		return a
	if v is Array or v is Dictionary:
		return v.duplicate(true)
	return v
