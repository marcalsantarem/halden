class_name IsoMath
## Projeção isométrica 2:1 (T-045, decisão 30): mundo (o mesmo do 2D: colisão, navegação,
## linha de visão, distâncias de combate) ↔ tela. Um passo de 1 px em +X no mundo anda
## (1, 0,5) na tela; em +Y, (-1, 0,5). Área preservada (determinante 1).
## Profundidade (ordem de desenho) = x + y do mundo, que é o "y da tela" × 2.

## Base da projeção: eixo X do mundo e eixo Y do mundo na tela.
const AXIS_X := Vector2(1.0, 0.5)
const AXIS_Y := Vector2(-1.0, 0.5)
## z_index = profundidade + Z_BASE, preso em [Z_MIN, Z_MAX] (o motor aceita ±4096).
## Cabe mundo com x + y até ~6000 px. O chão fica em FLOOR_Z, abaixo de tudo.
const Z_BASE := -2048
const Z_MIN := -3900
const Z_MAX := 3400
const FLOOR_Z := -4000


## Ponto do mundo → tela (sem câmera).
static func to_screen(w: Vector2) -> Vector2:
	return Vector2(w.x - w.y, (w.x + w.y) * 0.5)


## Ponto da tela (sem câmera) → mundo (no chão).
static func to_world(s: Vector2) -> Vector2:
	return Vector2(s.y + s.x * 0.5, s.y - s.x * 0.5)


## A projeção como Transform2D (mundo → tela). A câmera iso a põe no canvas.
static func transform() -> Transform2D:
	return Transform2D(AXIS_X, AXIS_Y, Vector2.ZERO)


## Inversa da base (tela → mundo, sem translação): filho de um nó do mundo com esta
## transformação desenha em px de tela (sprites sem distorção).
static func inverse_basis() -> Transform2D:
	return Transform2D(Vector2(0.5, -0.5), Vector2(1.0, 1.0), Vector2.ZERO)


## Profundidade do ponto do mundo (maior = mais na frente).
static func depth(w: Vector2) -> float:
	return w.x + w.y


## z_index para desenhar o ponto do mundo na ordem de profundidade.
static func z_for(w: Vector2) -> int:
	return clampi(int(roundf(depth(w))) + Z_BASE, Z_MIN, Z_MAX)


## Retângulo na tela que contém o retângulo do mundo projetado (losango).
static func screen_bounds(r: Rect2) -> Rect2:
	var a := to_screen(r.position)
	var b := to_screen(Vector2(r.end.x, r.position.y))
	var c := to_screen(r.end)
	var d := to_screen(Vector2(r.position.x, r.end.y))
	return Rect2(Vector2(d.x, a.y), Vector2(b.x - d.x, c.y - a.y))


## Direção em 8 sentidos de um vetor NA TELA: 0 = direita, 1 = baixo-direita, 2 = baixo,
## 3 = baixo-esquerda, 4 = esquerda, 5 = cima-esquerda, 6 = cima, 7 = cima-direita.
## Vetor nulo: current.
static func dir8(screen_v: Vector2, current := 2) -> int:
	if screen_v.length_squared() < 0.0001:
		return current
	return posmod(int(roundf(screen_v.angle() / (PI / 4.0))), 8)


## Ponto único de conversão do vetor de entrada (teclas/joysticks, na tela) para direção no
## mundo. Padrão: relativo à tela (cima = sobe na tela), mantendo a intensidade. O AG01
## (T-048) decide o mapeamento final aqui.
static func input_to_world(v: Vector2) -> Vector2:
	if v.length_squared() < 0.000001:
		return Vector2.ZERO
	return to_world(v).normalized() * v.length()
