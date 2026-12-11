extends "res://tests/test_case.gd"
## Esteira de arte iso (T-050, decisão 33): folhas 48×48 com o pé no slice "pe", sem sombra
## no sprite (o jogo desenha), tags de uma vez (repeat 1). Folhas 2D 32×48 removidas (T-055).

const ISO_FOOT := Vector2(24, 46)

var data := CombatData.load_default()
var nodes: Array = []


func _teardown() -> void:
	for n in nodes:
		if is_instance_valid(n):
			n.free()
	nodes.clear()


func _tag(name: String, from: int, to: int, extra := {}) -> Dictionary:
	var t := {"name": name, "from": from, "to": to, "direction": "forward"}
	t.merge(extra)
	return t


func _sheet(w: int, h: int, n: int, tags: Array, slices := []) -> Dictionary:
	var frames: Array = []
	for i in n:
		frames.append({"frame": {"x": i * w, "y": 0, "w": w, "h": h}, "duration": 100})
	return {"frames": frames, "meta": {"image": "x.png", "frameTags": tags, "slices": slices}}


func test_iso_sheets_are_48x48_with_foot_slice() -> void:
	for path in [SpriteSheet.PROTAGONIST, SpriteSheet.INFECTED]:
		assert_true(path.ends_with("_iso_48x48.json"), path)
		assert_eq(SpriteSheet.foot_of(path), ISO_FOOT, "pé do slice pe %s" % path)
		var sf := SpriteSheet.load_frames(path)
		var tex: Texture2D = sf.get_frame_texture(&"idle_s", 0)
		assert_eq(tex.get_size(), Vector2(48, 48), "quadro 48×48 %s" % path)
		var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		assert_eq(String(parsed["meta"]["image"]), path.get_file().get_basename() + ".png", "meta.image só o nome")
	assert_false(FileAccess.file_exists("res://assets/sprites/iso/protagonista_iso_32x48.json"), "32×48 iso removido")
	assert_false(FileAccess.file_exists("res://assets/sprites/iso/infectado_comum_iso_32x48.json"))
	assert_false(FileAccess.file_exists("res://assets/sprites/protagonista_32x48.json"), "folha 2D removida")
	assert_false(FileAccess.file_exists("res://assets/sprites/infectado_comum_32x48.json"))


func test_foot_from_slice_or_bottom_center() -> void:
	var sl := [{"name": "pe", "keys": [{"frame": 0, "bounds": {"x": 2, "y": 1, "w": 40, "h": 40},
		"pivot": {"x": 20, "y": 44}}]}]
	var with_slice := _sheet(48, 48, 1, [], sl)
	assert_eq(SpriteSheet.read_foot("res://x.json", with_slice["meta"], with_slice["frames"]), Vector2(22, 45), "bounds + pivô")
	var plain := _sheet(48, 48, 1, [])
	assert_eq(SpriteSheet.read_foot("res://x.json", plain["meta"], plain["frames"]), Vector2(24, 48), "sem slice: centro-baixo")
	var other := _sheet(48, 48, 1, [], [{"name": "outro", "keys": []}])
	assert_eq(SpriteSheet.read_foot("res://x.json", other["meta"], other["frames"]), Vector2(24, 48))


func test_repeat_one_plays_once() -> void:
	var sheet := _sheet(48, 48, 6, [_tag("idle_s", 0, 1), _tag("shoot_s", 2, 3, {"repeat": "1"}),
		_tag("hit_s", 4, 5, {"repeat": 1})])
	var sf := SpriteSheet.frames_from(sheet, null)
	assert_true(sf.get_animation_loop(&"idle_s"), "sem repeat: repete")
	assert_false(sf.get_animation_loop(&"shoot_s"), "repeat \"1\": uma vez")
	assert_false(sf.get_animation_loop(&"hit_s"), "repeat 1 numérico: uma vez")
	assert_eq(sf.get_frame_count(&"shoot_s"), 2)
	# Terminada, a animação de uma vez não recomeça ao reaplicar a direção.
	var s := AnimatedSprite2D.new()
	s.sprite_frames = sf
	s.animation = &"shoot_s"
	s.frame = 1
	s.stop()
	SpriteSheet.apply(s, false, 2)  # idle_s: troca e toca
	assert_eq(String(s.animation), "idle_s")
	assert_true(s.is_playing())
	s.free()


func test_iso_sprite_has_no_shadow() -> void:
	# A sombra antiga (elipse 14×6 no pé) não está inteira em nenhum quadro.
	var old: Array = []
	for y in range(40, 48):
		for x in 48:
			var gx := x + 0.5 - ISO_FOOT.x
			var gy := (ISO_FOOT.y - (y + 0.5)) / sin(deg_to_rad(30.0))
			if (gx / 7.5) ** 2 + (gy / 6.0) ** 2 <= 1.0:
				old.append(Vector2i(x, y))
	assert_true(old.size() > 20)
	for path in [SpriteSheet.PROTAGONIST, SpriteSheet.INFECTED]:
		var sf := SpriteSheet.load_frames(path)
		var tex: AtlasTexture = sf.get_frame_texture(&"idle_s", 0)
		var img := tex.atlas.get_image()
		if img.is_compressed():
			img.decompress()
		for anim in sf.get_animation_names():
			for i in sf.get_frame_count(anim):
				var r := Rect2i(sf.get_frame_texture(anim, i).region)
				var full := true
				for p in old:
					if img.get_pixelv(r.position + p).a < 0.5:
						full = false
						break
				assert_false(full, "%s %s %d sem sombra" % [path.get_file(), anim, i])


func test_game_draws_shadow_under_body() -> void:
	var rects := IsoActorView.shadow_rects()
	assert_false(rects.is_empty())
	var box := Rect2(rects[0])
	for r in rects:
		box = box.merge(r)
	assert_eq(box.size, Vector2(14, 6), "elipse 14×6 na tela")
	assert_true(absf(box.get_center().x) <= 0.5 and absf(box.get_center().y) <= 0.5, "centrada no pé (%s)" % box)
	var p := Player.new()
	p._ready()
	p.setup(data)
	nodes.append(p)
	var v := IsoActorView.attach(p)
	assert_eq(p.sprite.offset, -ISO_FOOT, "pé do slice no sprite iso")
	assert_eq(p.sprite.get_parent(), v, "sprite é filho da vista: desenha sobre a sombra")
	assert_true(SpriteSheet.load_frames(p.sheet).get_animation_loop(&"walk_s"), "idle/walk repetem")
	_teardown()


func test_moan_eyes_relative_to_iso_foot() -> void:
	var e := Infected.new()
	e._ready()
	e.setup(data["enemies"]["common"])
	nodes.append(e)
	IsoActorView.attach(e)
	assert_eq(e.sprite.offset, -ISO_FOOT)
	var eyes: Array = SpriteSheet.pixels_with(e.sheet, &"idle_s", Infected.EYE_COLORS)
	var any := false
	for fr in eyes:
		for px in fr:
			any = true
			var q: Vector2 = px[0]
			assert_true(q.y < -20.0 and absf(q.x) < 12.0, "olho na cabeça, relativo ao pé (%s)" % q)
	assert_true(any, "olhos achados de frente")
	_teardown()


func _pngs_in(dir: String, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() == "png":
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_pngs_in(dir.path_join(d), out)


func test_sprite_sheets_fit_webgl() -> void:
	# T-090: o WebGL não aceita textura acima de 8192 px (mostra um quadrado preto).
	var pngs: Array = []
	_pngs_in("res://assets/sprites", pngs)
	assert_true(pngs.size() >= 3, "folhas achadas")
	for p in pngs:
		var tex: Texture2D = load(p)
		assert_true(tex != null, p)
		if tex:
			assert_true(tex.get_width() <= 8192 and tex.get_height() <= 8192, "%s %s" % [p, tex.get_size()])
	# Em grade, os quadros saem do x/y do JSON: ferido e protagonista com todas as tags 48×48.
	for path in [SpriteSheet.PROTAGONIST, SpriteSheet.WOUNDED]:
		var sf := SpriteSheet.load_frames(path)
		assert_true(sf.has_animation(&"idle_s") and sf.has_animation(&"walk_n"), path)
		var tex: Texture2D = sf.get_frame_texture(&"idle_s", 0)
		var size: Vector2 = (tex as AtlasTexture).atlas.get_size()
		for anim in sf.get_animation_names():
			for i in sf.get_frame_count(anim):
				var r: Rect2 = (sf.get_frame_texture(anim, i) as AtlasTexture).region
				assert_eq(r.size, Vector2(48, 48), "%s %s %d" % [path.get_file(), anim, i])
				assert_true(r.end.x <= size.x and r.end.y <= size.y, "%s %s %d dentro" % [path.get_file(), anim, i])
