class_name LightConfig
## Valores de luz em data/luz.json (T-020): ambiente, lanterna, penumbra do jogador e sombras.
## Chave que faltar no JSON usa o padrão daqui.

const DEFAULT_PATH := "res://data/luz.json"
const DEFAULTS := {
	# dia_neblina (T-062): a CAMPANHA de dia depois de dormir (meio-dia nublado).
	"ambiente": {"noite": [0.2, 0.2, 0.26], "dia": [0.45, 0.45, 0.5], "dia_neblina": [0.66, 0.68, 0.7]},
	"lanterna": {"alcance_px": 270.0, "energia": 1.5, "cor": [1.0, 0.92, 0.72], "queda": 0.45},
	"penumbra": {"raio_px": 96.0, "energia": 0.85, "cor": [0.6, 0.65, 0.8]},
	"sombras": {"ativas": true, "web_movel": false},
	# Origem do facho (T-048): lente da lanterna relativa ao pé, em px de TELA, por direção iso
	# (folha iso da T-046; no espelho sw/w/nw a lanterna troca de mão).
	"origem_lanterna_iso": {"s": [-7, -19], "se": [3, -18], "e": [11, -21], "ne": [13, -25], "n": [7, -30],
		"nw": [-13, -25], "w": [-11, -21], "sw": [-3, -18]},
	# Neblina do dia (T-062): véu de tela (cor, alfa no meio e nas bordas) e faixas que andam.
	"neblina": {"cor": [0.82, 0.84, 0.86], "alfa": 0.12, "alfa_borda": 0.3, "faixas": 3, "alfa_faixa": 0.1, "velocidade_px": 6.0},
	# Luzes de cenário da campanha (T-052), por tipo (data/mundo/*.json "luzes").
	"cenario": {
		"poste": {"cor": [1.0, 0.7, 0.36], "raio_px": 120.0, "energia": 0.9, "pisca": false, "luminaria": false},
		"lampada": {"cor": [1.0, 0.85, 0.62], "raio_px": 80.0, "energia": 0.8, "pisca": true, "luminaria": true},
	},
}
## Direção iso (IsoMath.dir8: 0 = e ... 2 = s ... 6 = n) -> chave em origem_lanterna_iso.
const DIR8_KEYS := ["e", "se", "s", "sw", "w", "nw", "n", "ne"]

static var _cached: Dictionary = {}


## Valores do arquivo padrão (lidos uma vez).
static func get_default() -> Dictionary:
	if _cached.is_empty():
		_cached = load_file(DEFAULT_PATH)
	return _cached


## Lê o JSON e completa com DEFAULTS; arquivo ausente ou inválido: só os padrões.
static func load_file(path: String) -> Dictionary:
	var parsed: Variant = null
	if FileAccess.file_exists(path):
		parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		parsed = {}
	return merge(parsed)


## DEFAULTS com as seções de data por cima (um nível dentro de cada seção).
static func merge(data: Dictionary) -> Dictionary:
	var out := {}
	for section in DEFAULTS:
		var d: Dictionary = DEFAULTS[section].duplicate(true)
		var src: Variant = data.get(section, {})
		if typeof(src) == TYPE_DICTIONARY:
			for k in src:
				if not d.has(k):
					if section == "ambiente" and typeof(src[k]) == TYPE_ARRAY:
						d[k] = src[k]  # T-077: perfis novos (ex.: interior_noite)
					continue
				if typeof(src[k]) == typeof(d[k]) or (_is_num(src[k]) and _is_num(d[k])):
					d[k] = src[k]
		out[section] = d
	return out


static func color(arr: Variant, fallback := Color.WHITE) -> Color:
	if typeof(arr) != TYPE_ARRAY or arr.size() < 3:
		return fallback
	return Color(float(arr[0]), float(arr[1]), float(arr[2]))


## Offset da lente (relativo ao pé, px de tela) para a direção iso dir8; sem dado válido: (0, 0).
static func hand_offset(cfg: Dictionary, dir8: int) -> Vector2:
	var arr: Variant = cfg.get("origem_lanterna_iso", {}).get(DIR8_KEYS[posmod(dir8, 8)], [])
	if typeof(arr) != TYPE_ARRAY or arr.size() < 2 or not _is_num(arr[0]) or not _is_num(arr[1]):
		return Vector2.ZERO
	return Vector2(float(arr[0]), float(arr[1]))


static func ambient(cfg: Dictionary, night: bool) -> Color:
	return ambient_profile(cfg, "noite" if night else "dia")


## Ambiente pelo nome do perfil ("noite", "dia", "dia_neblina"); sem perfil: o da noite.
static func ambient_profile(cfg: Dictionary, profile: String) -> Color:
	var a: Dictionary = cfg["ambiente"]
	return color(a.get(profile, a["noite"]), Color(0.2, 0.2, 0.26))


## Sombras ligadas? No navegador de celular podem vir desligadas: lá as sombras 2D
## falham e apagam o chão inteiro dentro da luz (captura do dono, T-020).
static func shadows(cfg: Dictionary, web_mobile := is_web_mobile()) -> bool:
	var s: Dictionary = cfg["sombras"]
	if not bool(s["ativas"]):
		return false
	return bool(s["web_movel"]) or not web_mobile


static func is_web_mobile() -> bool:
	return OS.has_feature("web_android") or OS.has_feature("web_ios")


static func _is_num(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT
