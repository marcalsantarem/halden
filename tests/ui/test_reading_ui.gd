extends "res://tests/test_case.gd"
## Caixa de diálogo e tela de documento (T-059).

const View := preload("res://src/ui/reading_view.gd")
const SIZE := Vector2(384, 216)

var _closed := []


func _ui() -> GameUi:
	var ui := GameUi.new()
	ui.dialogue_closed.connect(func(): _closed.append(&"dialogue"))
	ui.document_closed.connect(func(): _closed.append(&"document"))
	return ui


func test_dialogue_types_then_advances() -> void:
	var ui := _ui()
	assert_false(ui.is_reading())
	ui.show_dialogue(["Ótimo. Estrada fechada.", "Aquela lanchonete... talvez tenha um telefone."] as Array[String])
	assert_true(ui.is_reading())
	assert_eq(ui.reading.mode, ReadingState.Mode.DIALOGUE)
	assert_eq(int(ui.reading.shown), 0, "começa sem letras")
	ui.reading.tick(0.1)
	var part := int(ui.reading.shown)
	assert_true(part > 0 and part < ui.reading.line_len(), "letra a letra")
	ui.advance_dialogue()
	assert_true(ui.reading.line_done(), "1º toque completa a fala")
	assert_eq(ui.reading.index, 0)
	ui.advance_dialogue()
	assert_eq(ui.reading.index, 1, "2º toque passa à próxima")
	assert_eq(int(ui.reading.shown), 0)
	ui.reading.tick(10.0)
	assert_true(ui.reading.line_done())
	assert_eq(_closed, [])
	ui.advance_dialogue()
	assert_false(ui.is_reading(), "fecha depois da última")
	assert_eq(_closed, [&"dialogue"])
	ui.free()


func test_empty_dialogue_closes_at_once() -> void:
	var ui := _ui()
	ui.show_dialogue([] as Array[String])
	assert_false(ui.is_reading())
	assert_eq(_closed, [&"dialogue"])
	ui.free()


func test_document_opens_and_closes() -> void:
	var ui := _ui()
	ui.set_documents_read(2, 4)
	ui.show_document(&"bilhete_caixa")
	assert_true(ui.is_reading())
	assert_eq(ui.reading.mode, ReadingState.Mode.DOCUMENT)
	assert_eq(ui.reading.doc.titulo, "BILHETE NO CAIXA")
	assert_eq(ui.reading.doc.local, "Balcão da lanchonete")
	assert_eq(UiText.t("read.counter", {n = ui.reading.docs_read, total = ui.reading.docs_total}), "DOCUMENTOS 2/24")
	ui.advance_dialogue()
	assert_true(ui.is_reading(), "avançar diálogo não fecha documento")
	ui.close_document()
	assert_false(ui.is_reading())
	assert_eq(_closed, [&"document"])
	ui.free()


func test_forest_document_opens() -> void:
	var ui := _ui()
	ui.set_documents_read(5, 3)
	ui.show_document(&"ordem_servico")
	assert_true(ui.is_reading(), "documento da floresta abre pelo id")
	assert_eq(ui.reading.doc_id, &"ordem_servico")
	assert_true(String(ui.reading.doc.titulo) != "")
	assert_eq(ui.reading.docs_total, 24, "total = documentos de todos os mapas (T-101; centro T-134)")
	ui.close_document()
	for id in [&"aviso_cerca", &"anotacao_trabalhador", &"aviso_agua"]:
		ui.show_document(id)
		assert_true(ui.is_reading(), String(id))
		ui.close_document()
	ui.free()


func test_document_data_from_caller() -> void:
	var ui := _ui()
	ui.show_document(&"de_fora", {titulo = "Nota", local = "Ali", texto = "Oi."})
	assert_true(ui.is_reading())
	assert_eq(ui.reading.doc.titulo, "Nota")
	ui.close_document()
	ui.free()


func test_unknown_document_does_not_hang() -> void:
	var ui := _ui()
	ui.show_document(&"nao_existe")
	assert_false(ui.is_reading())
	assert_eq(_closed, [&"document"], "quem chamou não fica esperando")
	ui.free()


func test_opening_replaces_and_closes_previous() -> void:
	var ui := _ui()
	ui.show_dialogue(["Trancada."] as Array[String])
	ui.show_document(&"panfleto_halden")
	assert_eq(_closed, [&"dialogue"])
	assert_eq(ui.reading.doc_id, &"panfleto_halden")
	ui.free()


func test_wrap_and_reveal() -> void:
	var w := ReadingState.wrap("um dois tres\n\nquatro", 7)
	assert_eq(w, PackedStringArray(["um dois", "tres", "", "quatro"]))
	assert_eq(ReadingState.reveal(w, 9), PackedStringArray(["um dois", "tr"]))
	assert_eq(ReadingState.wrap("abcdefghij", 4), PackedStringArray(["abcd", "efgh", "ij"]))
	assert_eq(ReadingState.clean("— R."), "- R.")


func test_document_scroll_limits() -> void:
	var ui := _ui()
	ui.show_document(&"livro_motel")
	var text: String = ui.reading.doc.texto
	var max_s := View.document_max_scroll(SIZE, text)
	ui.reading.scroll_by(-3, max_s)
	assert_eq(ui.reading.scroll, 0)
	ui.reading.scroll_by(99, max_s)
	assert_eq(ui.reading.scroll, max_s)
	ui.free()


func test_layout_fits_screen() -> void:
	var screen := Rect2(Vector2.ZERO, SIZE)
	var d := View.dialogue_layout(SIZE)
	assert_true(screen.encloses(d.box), "caixa na tela")
	assert_true(screen.encloses(d.portrait), "retrato na tela")
	assert_eq((d.portrait as Rect2).size, Vector2(64, 64))
	assert_true((d.box as Rect2).end.y > SIZE.y * 0.75, "caixa embaixo")
	assert_true((d.text as Rect2).position.x >= (d.portrait as Rect2).end.x, "texto à direita do retrato")
	var doc := View.document_layout(SIZE)
	assert_true(screen.encloses(doc.paper), "papel na tela")
	assert_true((doc.paper as Rect2).encloses(doc.body))
	assert_true(absf((doc.paper as Rect2).get_center().x - SIZE.x / 2.0) <= 1.0, "papel no centro")
	assert_true(View.TEXT_SCALE >= 1, "texto ≥ texto dos botões (escala 1)")
	assert_true(View.body_lines(doc.body) >= 10)


func test_all_texts_have_glyphs() -> void:
	var texts: Array = []
	for k in ["read.counter", "read.dialogue_pc", "read.close_pc", "read.close_touch", "read.scroll_pc", "read.scroll_touch"]:
		assert_true(UiText.t(k) != k, "chave %s" % k)
		texts.append(UiText.t(k, {n = 2, total = 4}))
	var f := FileAccess.open("res://data/i18n/prologo_pt_BR.json", FileAccess.READ)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	for id in data.falas:
		texts.append_array(data.falas[id])
	for id in data.documentos:
		for key in ["titulo", "local", "texto"]:
			texts.append(data.documentos[id][key])
	for t in texts:
		for ch in ReadingState.clean(String(t)):
			if ch != "\n":
				assert_true(PixelFont.has_glyph(ch), "sem desenho para '%s' em: %s" % [ch, t])


func test_scene_has_reading_view_above_touch() -> void:
	var node: GameUi = load("res://src/ui/game_ui.tscn").instantiate()
	var r := node.get_node_or_null(^"Reading")
	assert_not_null(r, "nó Reading")
	assert_true(r.get_index() > node.get_node(^"Touch").get_index(), "recebe a entrada antes dos controles de toque")
	node.free()
