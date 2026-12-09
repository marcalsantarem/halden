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
