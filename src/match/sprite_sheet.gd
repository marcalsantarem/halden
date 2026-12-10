class_name SpriteSheet
extends RefCounted
## Folhas de sprite exportadas do Aseprite (PNG em faixa + JSON "json-array" com tags):
## monta um SpriteFrames com uma animação por tag e o tempo (ms) de cada quadro.
## Tags: idle/walk × down/up/side (side = perfil direito; esquerda = flip_h).

const PROTAGONIST := "res://assets/sprites/protagonista_32x48.json"
const INFECTED := "res://assets/sprites/infectado_comum_32x48.json"
## Folhas iso (T-046): tags idle/walk × s, se, e, ne, n; sw, w e nw = se, e e ne com flip_h.
const PROTAGONIST_ISO := "res://assets/sprites/iso/protagonista_iso_32x48.json"
const INFECTED_ISO := "res://assets/sprites/iso/infectado_comum_iso_32x48.json"
## Folha 2D → folha iso do mesmo personagem.
const ISO_SHEETS := {PROTAGONIST: PROTAGONIST_ISO, INFECTED: INFECTED_ISO}
## dir8 (IsoMath: 0 = e ... 2 = s ... 6 = n) → [tag da folha iso, espelhar].
const ISO_DIRS := [["e", false], ["se", false], ["s", false], ["se", true], ["e", true],
	["ne", true], ["n", false], ["ne", false]]
## Pé do personagem (centro da sombra) dentro do quadro 32×48: fica no ponto de colisão.
const FOOT := Vector2(16, 46)
## Histerese na diagonal: para trocar entre lado e cima/baixo, o novo eixo precisa
## vencer o atual por esta fração (evita piscar a 45°).
const DIR_HYSTERESIS := 0.25

static var _cache := {}
static var _pixel_cache := {}


## SpriteFrames da folha (em cache: todos os personagens do mesmo tipo dividem).
static func load_frames(json_path: String) -> SpriteFrames:
	if _cache.has(json_path):
		return _cache[json_path]
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if not (parsed is Dictionary):
		push_error("SpriteSheet: JSON inválido em %s" % json_path)
		return sf
	var meta: Dictionary = parsed.get("meta", {})
	var tex: Texture2D = load(json_path.get_base_dir().path_join(String(meta.get("image", ""))))
	var frames: Array = parsed.get("frames", [])
	for tag in meta.get("frameTags", []):
		var anim := StringName(tag.get("name", ""))
		sf.add_animation(anim)
		sf.set_animation_loop(anim, true)
		sf.set_animation_speed(anim, 1000.0)  # duração de cada quadro em ms
		for i in range(int(tag.get("from", 0)), int(tag.get("to", -1)) + 1):
			var f: Dictionary = frames[i]
			var r: Dictionary = f.get("frame", {})
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(r.get("x", 0), r.get("y", 0), r.get("w", 0), r.get("h", 0))
			sf.add_frame(anim, at, float(f.get("duration", 100)))
	_cache[json_path] = sf
	return sf


## Direção (&"down", &"up", &"left", &"right") para o vetor v, partindo da atual:
## |x| > |y| → lado; senão cima/baixo, com histerese. Vetor nulo mantém a atual.
static func face_dir(v: Vector2, current: StringName = &"down") -> StringName:
	if v.length_squared() < 0.0001:
		return current
	var ax := absf(v.x)
	var ay := absf(v.y)
	var side_now := current == &"left" or current == &"right"
	var side: bool
	if side_now:
		side = ay <= ax * (1.0 + DIR_HYSTERESIS)
	else:
		side = ax > ay * (1.0 + DIR_HYSTERESIS)
	if side:
		if ax < 0.0001:
			return current
		return &"left" if v.x < 0.0 else &"right"
	if ay < 0.0001:
		return current
	return &"up" if v.y < 0.0 else &"down"


## Nome da animação para a direção: idle_/walk_ + down/up/side.
static func anim_for(walking: bool, dir: StringName) -> StringName:
	var d := "side" if dir == &"left" or dir == &"right" else String(dir)
	return StringName(("walk_" if walking else "idle_") + d)


## Toca a animação da direção no sprite (esquerda = perfil direito espelhado).
static func apply(s: AnimatedSprite2D, walking: bool, dir: StringName) -> void:
	s.play(anim_for(walking, dir))
	s.flip_h = dir == &"left"


## Nome da animação iso para a direção dir8: idle_/walk_ + s/se/e/ne/n.
static func iso_anim_for(walking: bool, dir8: int) -> StringName:
	return StringName(("walk_" if walking else "idle_") + String(ISO_DIRS[posmod(dir8, 8)][0]))


## Toca a animação iso da direção (sw, w e nw espelham se, e e ne), mantendo o quadro ao
## trocar só de direção (o passo não recomeça).
static func apply_iso(s: AnimatedSprite2D, walking: bool, dir8: int) -> void:
	var anim := iso_anim_for(walking, dir8)
	if s.animation != anim:
		var same_kind := String(s.animation).begins_with("walk_") == walking
		var frame := s.frame
		var progress := s.frame_progress
		s.play(anim)
		if same_kind and s.sprite_frames and s.sprite_frames.has_animation(anim):
			s.set_frame_and_progress(frame % maxi(1, s.sprite_frames.get_frame_count(anim)), progress)
	elif not s.is_playing():
		s.play(anim)
	s.flip_h = bool(ISO_DIRS[posmod(dir8, 8)][1])


## Sprite animado da folha, com o pé em (0, 0) e filtro nearest. Começa em idle_down (folha
## iso: idle_s).
static func make_sprite(json_path: String) -> AnimatedSprite2D:
	var s := AnimatedSprite2D.new()
	s.name = &"Sprite"
	s.sprite_frames = load_frames(json_path)
	s.centered = false
	s.offset = -FOOT
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var first := &"idle_down" if s.sprite_frames.has_animation(&"idle_down") else iso_anim_for(false, 2)
	s.animation = first
	s.play(first)
	return s


## Pixels de cada quadro da animação com uma das cores dadas em hex "rrggbb" (ex.: olhos),
## relativos ao pé: lista por quadro de [posição, cor].
static func pixels_with(json_path: String, anim: StringName, colors: Array) -> Array:
	var key := "%s|%s|%s" % [json_path, anim, str(colors)]
	if _pixel_cache.has(key):
		return _pixel_cache[key]
	var out: Array = []
	var sf := load_frames(json_path)
	if sf.has_animation(anim):
		for i in sf.get_frame_count(anim):
			var at: AtlasTexture = sf.get_frame_texture(anim, i)
			var img := at.atlas.get_image()
			var found: Array = []
			if img:
				if img.is_compressed():
					img.decompress()
				var r := Rect2i(at.region)
				for y in r.size.y:
					for x in r.size.x:
						var c := img.get_pixel(r.position.x + x, r.position.y + y)
						if c.a > 0.5 and colors.has(c.to_html(false)):
							found.append([Vector2(x, y) - FOOT, c])
			out.append(found)
	_pixel_cache[key] = out
	return out
