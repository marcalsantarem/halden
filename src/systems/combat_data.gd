class_name CombatData
## Carrega os números do combate (data/combate_ato1.json).
## Números inteiros no JSON viram int (o parser da Godot devolve float).

const DEFAULT_PATH := "res://data/combate_ato1.json"
## Ato II (T-132): só o que muda em relação ao Ato I (ex.: weapons.knife). Aplicado por cima.
const ACT2_PATH := "res://data/combate_ato2.json"


static func load_default() -> Dictionary:
	return load_file(DEFAULT_PATH)


## Números do Ato II: Ato I com data/combate_ato2.json aplicado por cima (chave a chave).
static func load_act2() -> Dictionary:
	return overlay(load_default(), load_file(ACT2_PATH))


## Cópia de base com top aplicado por cima: dicionários se misturam chave a chave; o resto troca.
## Chaves que começam com "_" (comentários do JSON) são ignoradas.
static func overlay(base: Dictionary, top: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	for k in top:
		if String(k).begins_with("_"):
			continue
		if typeof(top[k]) == TYPE_DICTIONARY and typeof(out.get(k)) == TYPE_DICTIONARY:
			out[k] = overlay(out[k], top[k])
		else:
			out[k] = top[k] if typeof(top[k]) != TYPE_DICTIONARY else (top[k] as Dictionary).duplicate(true)
	return out


## Lê um JSON de combate; devolve {} se faltar o arquivo ou o JSON for inválido.
static func load_file(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("CombatData: não leu %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("CombatData: JSON inválido em %s" % path)
		return {}
	return _ints(parsed)


static func _ints(value: Variant) -> Variant:
	match typeof(value):
		TYPE_FLOAT:
			return int(value) if value == floorf(value) else value
		TYPE_DICTIONARY:
			var d := {}
			for k in value:
				d[k] = _ints(value[k])
			return d
		TYPE_ARRAY:
			var a := []
			for v in value:
				a.append(_ints(v))
			return a
	return value
