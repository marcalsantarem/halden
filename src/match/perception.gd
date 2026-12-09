class_name Perception
## Percepção dos infectados e gatilho do modo turno (GDD 4.4; combate-turnos.md 1).
## Lógica pura: só funções static, testável sem cena.

const NOTICE_LIT_PX := 64.0  # proximidade com lanterna ligada
const NOTICE_DARK_PX := 36.0  # com lanterna desligada
const FLASHLIGHT_RANGE_PX := 210.0
const FLASHLIGHT_HALF_ANGLE := 0.42  # rad (~24°), meia abertura do cone
const TRIGGER_PX := 110.0  # alerta com linha de visão a até aqui: modo turno
const JOIN_PX := 200.0  # alertas a até aqui entram na luta
const TRACK_PX := 120.0  # perseguindo: segue o jogador no escuro até aqui
const DAY_SCALE := 0.75  # de dia percebem menos (GDD 4.12)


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


## Gatilho do modo turno: infectado perseguindo, com linha de visão, a até 110 px.
static func triggers_turn(chasing: bool, dist: float, los: bool) -> bool:
	return chasing and los and dist <= TRIGGER_PX


## Entra no encontro: alerta a até 200 px.
static func joins_encounter(alert: bool, dist: float) -> bool:
	return alert and dist <= JOIN_PX


## Perseguição em tempo real (entre 110 e 200 px, ou sem linha de visão).
static func is_chase_range(dist: float) -> bool:
	return dist > TRIGGER_PX and dist <= JOIN_PX
