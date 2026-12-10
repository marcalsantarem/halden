class_name IsoKit
extends RefCounted
## Manifesto do kit de tiles iso (T-051, `assets/tiles/iso/kit_iso.json`): peças por nome e
## texturas lidas da pasta do manifesto na hora (o PNG que o dono exportar por cima entra sozinho).

const DEFAULT_PATH := "res://assets/tiles/iso/kit_iso.json"

var path := DEFAULT_PATH
var cell := 16.0
var pieces: Dictionary = {}  # nome -> Dictionary da peça (campos do manifesto)
var _textures: Dictionary = {}


static func load_file(p_path := DEFAULT_PATH) -> IsoKit:
	var kit := IsoKit.new()
	kit.path = p_path
	var parsed: Variant = null
	if FileAccess.file_exists(p_path):
		parsed = JSON.parse_string(FileAccess.get_file_as_string(p_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("IsoKit: manifesto inválido em %s" % p_path)
		return kit
	kit.cell = float(parsed.get("celula_mundo", 16))
	for p in parsed.get("pecas", []):
		if typeof(p) == TYPE_DICTIONARY and p.has("nome"):
			kit.pieces[String(p["nome"])] = p
	return kit


func has(piece: String) -> bool:
	return pieces.has(piece)


func piece(name: String) -> Dictionary:
	return pieces.get(name, {})


## Âncora (px da imagem onde cai o canto (0, 0) do mundo da peça).
func anchor(name: String) -> Vector2:
	var a: Array = piece(name).get("ancora", [0, 0])
	return Vector2(float(a[0]), float(a[1]))


func size(name: String) -> Vector2:
	var s: Array = piece(name).get("tamanho", [0, 0])
	return Vector2(float(s[0]), float(s[1]))


## Caixa do conteúdo no mundo, relativa ao canto (0, 0) da peça.
func box(name: String) -> Rect2:
	var b: Array = piece(name).get("caixa_mundo", [0, 0, 0, 0])
	return Rect2(float(b[0]), float(b[1]), float(b[2]) - float(b[0]), float(b[3]) - float(b[1]))


func solid(name: String) -> bool:
	return bool(piece(name).get("solido", false))


func layer(name: String) -> String:
	return String(piece(name).get("camada", "objeto"))


func texture(name: String) -> Texture2D:
	if _textures.has(name):
		return _textures[name]
	var file := String(piece(name).get("arquivo", name + ".png"))
	var full := path.get_base_dir().path_join(file)
	var tex: Texture2D = load(full) if ResourceLoader.exists(full) else null
	_textures[name] = tex
	return tex
