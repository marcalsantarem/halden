class_name Bench
extends Node
## T-114: medição de desempenho. Só liga quando pedida:
## - navegador: `index.html?bench=ruas[&entrada=posto][&andar=1]`;
## - linha de comando: `-- --bench=ruas [--entrada=posto] [--andar]`.
## Abre a campanha direto no mapa (sem save, sem menu) e publica a cada segundo, em
## `window.ashfordBench` (web) e no console: FPS, tempos de processo/física, chamadas de desenho,
## objetos no quadro e nós. Com "andar", o jogador anda em quadrado pelo mapa (cenário variando).

const PERIOD_S := 1.0
const WALK_LEG_S := 3.0
const WALK_ACTIONS := [&"move_right", &"move_down", &"move_left", &"move_up"]

var map_id := ""
var entry := ""
var walk := false
var profile := false
## Experimentos (só medição): "luz", "sombra", "tiles", "fog", "infectados", "ui", separados por vírgula.
var disable := PackedStringArray()
var _t := 0.0
var _walk_t := 0.0
var _leg := -1
var _frames := 0
var _worst_ms := 0.0
var _samples := 0


## Lê o pedido (URL ou linha de comando); vazio: sem medição.
static func request() -> Dictionary:
	var out := {}
	if OS.has_feature("web"):
		var q: Variant = JavaScriptBridge.eval("location.search", true)
		for part in String(q if q != null else "").trim_prefix("?").split("&", false):
			var kv := part.split("=")
			out[kv[0].uri_decode()] = kv[1].uri_decode() if kv.size() > 1 else "1"
	else:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--"):
				var kv := a.substr(2).split("=")
				out[kv[0]] = kv[1] if kv.size() > 1 else "1"
	return out if String(out.get("bench", "")) != "" else {}


## Liga a medição se pedida (chamado pelo autoload Display).
static func maybe_attach(host: Node) -> void:
	var req := request()
	if req.is_empty():
		return
	var b := Bench.new()
	b.name = "Bench"
	b.map_id = String(req["bench"])
	b.entry = String(req.get("entrada", ""))
	b.walk = String(req.get("andar", "")) not in ["", "0"]
	b.profile = String(req.get("perfil", "")) not in ["", "0"]
	b.disable = String(req.get("sem", "")).split(",", false)
	host.add_child.call_deferred(b)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000
	CampaignWorld.pending = {"mapa": map_id, "entrada": entry, "player": {"pos": [0, 0]}}
	get_tree().change_scene_to_file.call_deferred(CampaignWorld.SCENE)


func _process(delta: float) -> void:
	_frames += 1
	_worst_ms = maxf(_worst_ms, delta * 1000.0)
	_t += delta
	if walk:
		_walk(delta)
	if _t >= PERIOD_S:
		_publish()
		_t = 0.0
		_frames = 0
		_worst_ms = 0.0


func _walk(delta: float) -> void:
	_walk_t += delta
	var leg := int(_walk_t / WALK_LEG_S) % WALK_ACTIONS.size()
	if leg == _leg:
		return
	if _leg >= 0:
		Input.action_release(WALK_ACTIONS[_leg])
	Input.action_press(WALK_ACTIONS[leg])
	_leg = leg


func _publish() -> void:
	_samples += 1
	var m := {
		"n": _samples,
		"fps": snappedf(_frames / _t, 0.1),
		"worst_ms": snappedf(_worst_ms, 0.1),
		"process_ms": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.01),
		"physics_ms": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.01),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"scene": get_tree().current_scene.scene_file_path if get_tree().current_scene else "",
	}
	if _samples == 2 and not disable.is_empty():
		apply_disable()
	if profile and _samples == 3:
		m["perfil"] = profile_scripts()
		m["itens"] = count_visible_items()
	var js := JSON.stringify(m)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.ashfordBench = %s; (window.ashfordBenchLog = window.ashfordBenchLog || []).push(window.ashfordBench);" % js, true)
	print("BENCH ", js)


## Custo médio (µs) de cada _process/_physics_process ativo, por script, chamando-o à parte
## (estimativa grosseira: repete o quadro do nó; só para achar o mais caro).
func profile_scripts(reps := 10) -> Dictionary:
	var res := {}
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n == self or n.get_script() == null:
			continue
		for m in [&"_process", &"_physics_process"]:
			var on := n.is_processing() if m == &"_process" else n.is_physics_processing()
			if not on or not n.has_method(m):
				continue
			var t := Time.get_ticks_usec()
			for i in reps:
				n.call(m, 1.0 / 60.0)
			var key := "%s.%s" % [(n.get_script() as Script).resource_path.get_file(), m]
			res[key] = snappedf(float(res.get(key, 0.0)) + float(Time.get_ticks_usec() - t) / reps, 0.1)
	return res


## Itens de desenho visíveis por ramo (filhos da cena e das CanvasLayer): acha o que pesa.
func count_visible_items() -> Dictionary:
	var res := {}
	var scene := get_tree().current_scene
	if scene == null:
		return res
	for top in scene.find_children("*", "", true, false):
		if top.get_parent() != scene and not (top.get_parent() is CanvasLayer):
			continue
		if top is CanvasLayer:
			continue
		var n := 0
		var stack: Array[Node] = [top]
		while not stack.is_empty():
			var c: Node = stack.pop_back()
			if c is CanvasItem and not (c as CanvasItem).is_visible_in_tree():
				continue
			if c is CanvasItem:
				n += 1
			stack.append_array(c.get_children())
		res["%s/%s" % [top.get_parent().name, top.name]] = n
	return res


func apply_disable() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	for n in scene.find_children("*", "", true, false):
		if "luz" in disable and n is Light2D:
			(n as Light2D).enabled = false
		if "sombra" in disable and n is Light2D:
			(n as Light2D).shadow_enabled = false
		if "tiles" in disable and n is IsoTiles:
			(n as IsoTiles).visible = false
		if "fog" in disable and n is Fog:
			(n as Fog).visible = false
		if "infectados" in disable and n is Infected:
			n.process_mode = Node.PROCESS_MODE_DISABLED
		if "ui" in disable and n is CanvasLayer:
			(n as CanvasLayer).visible = false
