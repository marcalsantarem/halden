class_name ActEnd
## Tela "FIM DO ATO I" (T-112, decisão 62). Desenhada pelo PrologueFlow no fim da igreja (trilha
## "fim") e pelo título quando CAMPANHA é escolhida com o Ato I concluído (aí com "ATO II EM BREVE").
## O save fica: só ganha a marca FLAG (inventário e mundo seguem para o Ato II). REINICIAR SAVE
## apaga tudo, a marca inclusive.

const FLAG := "ato1_concluido"
const MUSIC := &"musica_menu"
const TEXT := Color(0.92, 0.9, 0.82)
const DIM := Color(0.55, 0.55, 0.57)
const ACCENT := Color(0.78, 0.16, 0.14)
const TITLE_IN_S := 1.2  # fade do título
const SUB_DELAY_S := 1.0  # o subtítulo entra depois do título
const HINT_DELAY_S := 1.0  # antes disso não há dica (o clique ainda não fecha)


## Marca no save que o Ato I terminou, sem apagar o resto. Sem save, cria um só com a marca.
static func mark_done(path: String) -> bool:
	var snap := SaveState.read_file(path)
	if snap.is_empty():
		snap = {"version": SaveState.VERSION}
	snap[FLAG] = true
	return SaveState.write_file(path, snap)


static func is_done(path: String) -> bool:
	return bool(SaveState.read_file(path).get(FLAG, false))


## Fundo preto (opacidade `alpha`), título com fade em `t`, subtítulo e dica.
## `soon`: subtítulo "ATO II EM BREVE" (título do menu) em vez de "PROGRESSO SALVO".
static func draw(ci: CanvasItem, size: Vector2, safe: Vector4, alpha: float, t: float, touch_mode: bool, soon := false) -> void:
	if alpha <= 0.0:
		return
	ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, alpha))
	var cx := (safe.x + size.x - safe.z) / 2.0
	var top := safe.y
	var bottom := size.y - safe.w
	var ta := clampf(t / TITLE_IN_S, 0.0, 1.0) * alpha
	var title := UiText.t("act_end.title")
	var sc := 3 if PixelFont.measure(title, 3) <= size.x - safe.x - safe.z - 16.0 else 2
	var y := roundf(top + (bottom - top) * 0.4 - PixelFont.LINE_H * sc / 2.0)
	PixelFont.draw_centered(ci, cx + 1, y + 1, title, Color(0.2, 0.02, 0.02, ta), sc, false)
	PixelFont.draw_centered(ci, cx, y, title, Color(TEXT, ta), sc, false)
	var lw := roundf(PixelFont.measure(title, sc) * clampf(t / TITLE_IN_S, 0.0, 1.0))
	var ly := y + PixelFont.LINE_H * sc + 4.0
	ci.draw_rect(Rect2(roundf(cx - lw / 2.0), ly, lw, 1), Color(ACCENT, ta))
	var sa := clampf((t - SUB_DELAY_S) / TITLE_IN_S, 0.0, 1.0) * alpha
	var sub := UiText.t("act_end.soon" if soon else "act_end.saved")
	PixelFont.draw_centered(ci, cx, ly + 8.0, sub, Color(DIM if not soon else TEXT, sa), 1, false)
	if t >= HINT_DELAY_S + SUB_DELAY_S:
		var hint := UiText.t("act_end.hint_touch" if touch_mode else "act_end.hint_pc")
		PixelFont.draw_centered(ci, cx, bottom - 14.0, hint, Color(DIM, alpha * (0.6 + 0.4 * absf(sin(t * 2.0)))), 1, false)
