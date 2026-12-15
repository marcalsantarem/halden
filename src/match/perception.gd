class_name Perception
## Percepção dos infectados e gatilho do modo turno (GDD 4.4; combate-turnos.md 1).
## Lógica pura: só funções static, testável sem cena.

const NOTICE_LIT_PX := 64.0  # proximidade com lanterna ligada
const NOTICE_DARK_PX := 36.0  # com lanterna desligada
const FLASHLIGHT_RANGE_PX := 210.0
const FLASHLIGHT_HALF_ANGLE := 0.42  # rad (~24°), meia abertura do cone
## Padrões do gatilho; os valores reais vêm de data/combate_ato1.json (encounter) via configure().
const DEFAULT_TRIGGER_PX := 180.0  # alerta com linha de visão a até aqui: modo turno (T-035)
const DEFAULT_JOIN_PX := 200.0  # alertas a até aqui entram na luta
const TRACK_PX := 120.0  # perseguindo: segue o jogador no escuro até aqui
const DAY_SCALE := 0.75  # de dia percebem menos (GDD 4.12)

## T-100 (furtividade na campanha): visão em cone dos infectados do mapa, pela direção do olhar.
const SIGHT_PX := 150.0  # alcance com o jogador visível (dia, ou com luz)
const SIGHT_HALF_ANGLE := 0.9  # rad (~52°), meia abertura do cone de visão
const SIGHT_DARK_SCALE := 0.45  # noite e jogador sem luz
const SIGHT_CROUCH_SCALE := 0.55  # jogador agachado
const CLOSE_PX := 22.0  # sente o jogador em volta (fora do cone) até aqui
const CLOSE_CROUCH_PX := 12.0  # agachado
const CONFIRM_S := 0.6  # investigando, vendo o jogador por isso: persegue
## T-137 (roteiro 2.4, decisão 72): de dia (luz de dia, não fim de tarde) os comuns veem menos.
const DAY_SIGHT_SCALE := 0.75  # 150 → 112,5 px (agachado: 82,5 → ~62)

static var trigger_px := DEFAULT_TRIGGER_PX
static var join_px := DEFAULT_JOIN_PX


## Lê trigger_px e join_px da seção encounter do JSON de combate (chave ausente: padrão).
static func configure(encounter: Dictionary) -> void:
	trigger_px = float(encounter.get("trigger_px", DEFAULT_TRIGGER_PX))
	join_px = maxf(float(encounter.get("join_px", DEFAULT_JOIN_PX)), trigger_px)


## Distância em que o infectado percebe o jogador só pela proximidade.
static func notice_radius(flashlight_on: bool, night := true) -> float:
	var r := NOTICE_LIT_PX if flashlight_on else NOTICE_DARK_PX
	return r if night else r * DAY_SCALE


## O ponto está dentro do cone (alcance e ângulo), sem considerar paredes.
static func in_cone(origin: Vector2, facing: float, point: Vector2,
		reach := FLASHLIGHT_RANGE_PX, half_angle := FLASHLIGHT_HALF_ANGLE) -> bool:
	var v := point - origin
	if v.length() > reach:
		return false
	if v.length() < 1.0:
		return true
	return absf(angle_difference(facing, v.angle())) <= half_angle


## O infectado percebe o jogador: lanterna nele, ou proximidade; sempre exige linha de visão.
static func notices(dist: float, flashlight_on: bool, lit_by_flashlight: bool, los: bool, night := true) -> bool:
	if not los:
		return false
	if flashlight_on and lit_by_flashlight:
		return true
	return dist <= notice_radius(flashlight_on, night)


## Alcance da visão em cone: menor no escuro (noite sem luz no jogador) e com ele agachado.
static func sight_reach(dark: bool, crouching: bool, day_slow := false) -> float:
	var r := SIGHT_PX
	if day_slow:
		r *= DAY_SIGHT_SCALE
	if dark:
		r *= SIGHT_DARK_SCALE
	if crouching:
		r *= SIGHT_CROUCH_SCALE
	return r


## Raio em volta (fora do cone) em que sente o jogador.
static func close_radius(crouching: bool) -> float:
	return CLOSE_CROUCH_PX if crouching else CLOSE_PX


## Visão em cone (T-100): exige linha de visão (paredes e prédios cortam); vê no cone do olhar
## (facing, vetor no mundo) até sight_reach, ou bem perto em qualquer direção.
## day_slow (T-137): alcance do cone × DAY_SIGHT_SCALE; o raio em volta não muda.
static func sees(origin: Vector2, facing: Vector2, point: Vector2, los: bool, dark: bool, crouching: bool,
		day_slow := false) -> bool:
	if not los:
		return false
	var d := origin.distance_to(point)
	if d <= close_radius(crouching):
		return true
	if facing.length_squared() < 0.0001:
		return false
	return in_cone(origin, facing.angle(), point, sight_reach(dark, crouching, day_slow), SIGHT_HALF_ANGLE)


## Ouve um barulho de raio radius a dist px da origem.
static func hears(dist: float, radius: float) -> bool:
	return dist <= radius


## Perseguindo, continua vendo o jogador: linha de visão e (perto ou jogador iluminado).
static func keeps_track(dist: float, los: bool, player_lit: bool) -> bool:
	return los and (dist <= TRACK_PX or (player_lit and dist <= FLASHLIGHT_RANGE_PX))


## Gatilho do modo turno: infectado perseguindo, com linha de visão, a até trigger_px (180).
static func triggers_turn(chasing: bool, dist: float, los: bool) -> bool:
	return chasing and los and dist <= trigger_px


## Entra no encontro: alerta a até join_px (200).
static func joins_encounter(alert: bool, dist: float) -> bool:
	return alert and dist <= join_px


## Perseguição em tempo real (entre trigger_px e join_px, ou sem linha de visão).
static func is_chase_range(dist: float) -> bool:
	return dist > trigger_px and dist <= join_px
