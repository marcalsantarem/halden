extends "res://tests/test_case.gd"
## T-114: celular — desempenho do mapa das ruas (índice/culling das peças), PWA (atualização,
## manifesto) e toque (área do MENU).


func _preset_option(key: String) -> Variant:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	return cfg.get_value("preset.0.options", key, "")


## Alfa que cada peça deve ter (varredura completa, como antes do T-114).
func _expected_alpha(tiles: IsoTiles, foot: Vector2) -> Dictionary:
	var d := IsoMath.depth(foot)
	var rect := IsoWalls.focus_rect(foot)
	var inside := tiles.map.building_at(foot) if tiles.map.roof_hides else ""
	var roofs := IsoTiles.roofs_over(tiles.pieces, d, rect, inside, tiles.map.roof_hides)
	var room := tiles.map.room_at(foot)
	var out := {}
	for p in tiles.pieces:
		var want := 1.0
		if p.gated() and not p.shown(room, tiles.phase):
			want = 0.0
		elif p.roof and roofs.has(p.building):
			want = IsoTiles.ROOF_ALPHA
		elif inside != "" and p.building == inside and p.front:
			want = IsoTiles.INSIDE_ALPHA
		elif IsoTiles.fades(p, d, rect, inside):
			want = IsoWalls.FADE_ALPHA
		out[p] = want
	return out


func test_pieces_near_matches_full_scan() -> void:
	var tiles := IsoTiles.new()
	tiles.setup(WorldMap.load_file(WorldMap.path_for("ruas")), IsoKit.load_file(), null)
	assert_true(tiles.pieces.size() > 500, "ruas: mapa grande")
	for rect in [Rect2(-40, 100, 60, 80), Rect2(300, 400, 30, 30), Rect2(-900, 700, 250, 300)]:
		var near := tiles.pieces_near(rect)
		for p in tiles.pieces:
			if p.screen_rect.intersects(rect):
				assert_true(near.has(p), "peça %s fora do índice" % p.name)
		assert_true(near.size() < tiles.pieces.size() / 4, "índice filtra")
	tiles.free()


## O quadro olha só as peças perto do foco, mas o resultado é o da varredura completa,
## inclusive ao sair de perto (peças esmaecidas voltam a 1).
func test_process_same_result_as_full_scan() -> void:
	var m := WorldMap.load_file(WorldMap.path_for("ruas"))
	var tiles := IsoTiles.new()
	var focus := Node2D.new()
	tiles.setup(m, IsoKit.load_file(), focus)
	var spots: Array[Vector2] = []
	for p in tiles.pieces:
		if p.tall and spots.size() < 3 and (spots.is_empty() or spots[-1].distance_to(p.box.get_center()) > 200):
			spots.append(p.box.position - Vector2(4, 4))  # atrás de uma peça alta: esmaece
	spots.append(Vector2(-5000, -5000))  # longe de tudo: tudo volta a 1
	var faded_somewhere := false
	for foot in spots:
		focus.position = foot
		for i in 3:
			tiles._process(10.0)
		var want := _expected_alpha(tiles, foot)
		var wrong := 0
		for p in tiles.pieces:
			if not is_equal_approx(p.modulate.a, want[p]):
				wrong += 1
		assert_eq(wrong, 0, "alfas iguais à varredura completa em %s" % foot)
		faded_somewhere = faded_somewhere or tiles.faded_count() > 0
	assert_true(faded_somewhere, "alguma peça esmaeceu no caminho")
	assert_eq(tiles.faded_count(), _count_below_one(_expected_alpha(tiles, spots[-1])))
	tiles.free()
	focus.free()


func _count_below_one(want: Dictionary) -> int:
	var n := 0
	for p in want:
		if want[p] < 1.0:
			n += 1
	return n


## Peças agrupadas em blocos (some o bloco inteiro fora da tela).
func test_pieces_grouped_in_blocks() -> void:
	var tiles := IsoTiles.new()
	tiles.setup(WorldMap.load_file(WorldMap.path_for("ruas")), IsoKit.load_file(), null)
	var blocks := {}
	for p in tiles.pieces:
		assert_true(p.get_parent() != tiles and p.get_parent().get_parent() == tiles, "peça dentro de um bloco")
		blocks[p.get_parent()] = true
	assert_true(blocks.size() > 4 and blocks.size() < tiles.pieces.size() / 10, "%d blocos" % blocks.size())
	tiles.free()


## Build novo: assume na tela de carga, não recarrega no meio do jogo, procura ao voltar ao app.
func test_service_worker_update_flow() -> void:
	var head: String = _preset_option("html/head_include")
	for s in ["updatefound", "statechange", "postMessage('update')", "visibilitychange", "getElementById('status')"]:
		assert_true(head.contains(s), "falta %s" % s)


## Manifesto completo (ícone de 192 px, id e escopo) feito no build.
func test_manifest_patch_in_build() -> void:
	assert_true(FileAccess.file_exists("res://assets/icones/icone_192.png"))
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/icones/icone_192.png"))
	assert_eq(img.get_size(), Vector2i(192, 192))
	var sh := FileAccess.get_file_as_string("res://scripts/build_web.sh")
	for s in ["index.192x192.png", "\"short_name\"", "\"id\"", "\"scope\""]:
		assert_true(sh.contains(s), "build_web.sh sem %s" % s)


## MENU (14 px de altura): no toque, a área de acerto chega a ~26 px (≥ botões de 24 px).
func test_menu_touch_hit_area() -> void:
	var r := SimpleCombat.menu_button_rect(Vector2(384, 216))
	var hit := r.grow_individual(2, GameUi.MENU_TOUCH_GROW, 2, GameUi.MENU_TOUCH_GROW)
	assert_true(hit.size.y >= CombatUiLogic.BTN_H, "MENU no toque: %d px" % hit.size.y)
	var src := FileAccess.get_file_as_string("res://src/ui/touch_controls.gd")
	assert_true(src.contains("press_menu_button(pos, true)"), "toque usa a área maior")
