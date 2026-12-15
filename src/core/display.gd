extends Node
## Resolução interna: 216 px de altura; a largura acompanha a proporção da tela
## (mínimo 320 px, sem teto), ampliada sem suavização por fator não inteiro (T-021),
## para ocupar a tela inteira em paisagem. Só telas mais estreitas que 320:216
## (ex.: celular em pé) ficam com faixas em cima/embaixo (aspect "keep_height").

const BASE_HEIGHT := 216
const MIN_WIDTH := 320

var _last_size := Vector2i(-1, -1)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.size_changed.connect(_apply)
	_apply()
	Bench.maybe_attach(self)  # T-114: só com ?bench=<mapa> (web) ou --bench=<mapa>


## Retorna {"scale": float, "size": Vector2i} para o tamanho de janela dado.
static func compute(window_size: Vector2i) -> Dictionary:
	var h := maxi(window_size.y, 1)
	var scale := float(h) / BASE_HEIGHT
	# Arredonda para baixo: o "keep_height" estica a sobra na horizontal, sem faixa.
	var width := maxi(int(window_size.x * BASE_HEIGHT / h), MIN_WIDTH)
	if width == MIN_WIDTH:
		scale = minf(scale, float(window_size.x) / MIN_WIDTH)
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
