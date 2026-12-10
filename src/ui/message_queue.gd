class_name MessageQueue
extends RefCounted
## Mensagens curtas num lugar fixo: uma por vez, em fila (não se empilham na tela).
## Mensagens do mesmo grupo (ex.: todos os infectados de uma fase) viram uma linha só.

const SHOW_S := 1.1  # tempo de cada mensagem
const FAST_S := 0.45  # com fila, encurta para não atrasar o jogo
const MAX_PENDING := 3  # passou disso, descarta as mais antigas da fila
const MAX_CHARS := 72

var current := {}  # {text, color, group, t}
var pending: Array = []


func push(text: String, color := Color.WHITE, group := "") -> void:
	if text.is_empty():
		return
	if group != "":
		var last: Dictionary = pending.back() if not pending.is_empty() else current
		if not last.is_empty() and last.get("group", "") == group:
			var merged: String = last.text + " · " + text
			if merged.length() <= MAX_CHARS:
				last.text = merged
				if pending.is_empty():
					current.t = maxf(current.t, SHOW_S * 0.6)
				return
	pending.append({text = text, color = color, group = group, t = SHOW_S})
	while pending.size() > MAX_PENDING:
		pending.pop_front()
	if current.is_empty():
		_next()


## Avança o tempo; troca para a próxima quando a atual acaba.
func tick(delta: float) -> void:
	if current.is_empty():
		return
	var rate := 1.0 if pending.is_empty() else SHOW_S / FAST_S
	current.t -= delta * rate
	if current.t <= 0.0:
		_next()


func clear() -> void:
	current = {}
	pending.clear()


func visible_text() -> String:
	return current.get("text", "")


## Transparência para sumir no fim (0–1).
func alpha() -> float:
	if current.is_empty():
		return 0.0
	return clampf(current.t / 0.25, 0.0, 1.0)


func _next() -> void:
	current = pending.pop_front() if not pending.is_empty() else {}
