extends Node
## Resolução interna: 216 px de altura, largura de 320 a 500 px conforme a tela,
## ampliada por fator inteiro sem suavização (GDD 8.2). Sobra da tela vira faixa preta.

const BASE_HEIGHT := 216
const MIN_WIDTH := 320
const MAX_WIDTH := 500

var _last_size := Vector2i(-1, -1)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.size_changed.connect(_apply)
	_apply()


## Retorna {"scale": int, "size": Vector2i} para o tamanho de janela dado.
static func compute(window_size: Vector2i) -> Dictionary:
	var scale := mini(window_size.y / BASE_HEIGHT, window_size.x / MIN_WIDTH)
	scale = maxi(scale, 1)
	var width := clampi(window_size.x / scale, MIN_WIDTH, MAX_WIDTH)
	return {"scale": scale, "size": Vector2i(width, BASE_HEIGHT)}


## No navegador o `size_changed` nem sempre chega (ex.: abrir em retrato e girar):
## confere o tamanho real a cada quadro; só recalcula quando muda (custo: 1 comparação).
func _process(_delta: float) -> void:
	if get_tree().root.size != _last_size:
		_apply()


func _apply() -> void:
	var root := get_tree().root
	_last_size = root.size
	root.content_scale_size = compute(root.size)["size"]
