extends "res://tests/test_case.gd"
## T-113: textos em inglês. Cada data/i18n/*_pt_BR.json tem o par *_en.json com as mesmas chaves,
## tudo desenhável pela fonte pixel; chave faltando no inglês cai no pt_BR.

const DIR := "res://data/i18n/"


func _pairs() -> Array:
	var out := []
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with("_pt_BR.json"):
			out.append([DIR + f, DIR + f.trim_suffix("_pt_BR.json") + "_en.json"])
	return out


func _json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null


## Caminhos "a.b.c" de todas as folhas (listas contam pelo tamanho: "a.b[2]").
func _leaves(v: Variant, prefix: String, out: Dictionary) -> void:
	if v is Dictionary:
		for k in v:
			_leaves(v[k], (prefix + "." if prefix != "" else "") + String(k), out)
	elif v is Array:
		for i in v.size():
			_leaves(v[i], "%s[%d]" % [prefix, i], out)
	else:
		out[prefix] = String(v)


func test_every_pt_br_file_has_english_with_same_keys() -> void:
	var pairs := _pairs()
	assert_true(pairs.size() >= 5, "ui, prologo, floresta, posto, ruas")
	for p in pairs:
		var pt := {}
		var en := {}
		_leaves(_json(p[0]), "", pt)
		_leaves(_json(p[1]), "", en)
		assert_true(not en.is_empty(), "sem %s" % p[1])
		for k in pt:
			assert_true(en.has(k), "%s: falta %s" % [p[1], k])
		for k in en:
			assert_true(pt.has(k), "%s: sobra %s" % [p[1], k])


func test_english_texts_have_glyphs() -> void:
	var args := RegEx.create_from_string("\\{[a-z_]+\\}")  # {n}, {total}: trocados em UiText.t
	for p in _pairs():
		var en := {}
		_leaves(_json(p[1]), "", en)
		for k in en:
			var s := args.sub(ReadingState.clean(String(en[k])), "", true)
			assert_false(s.contains("@"), "%s %s: sem @" % [p[1], k])
			for ch in s:
				if ch != "\n":
					assert_true(PixelFont.has_glyph(ch), "%s %s: sem desenho para '%s'" % [p[1], k, ch])


func test_switch_locale_and_fallback() -> void:
	UiText.load_locale("en")
	assert_eq(UiText.t("menu.campaign"), "CAMPAIGN")
	assert_eq(UiText.t("lang.name"), "ENGLISH")
	assert_eq(UiText.current_locale(), "en")
	UiText._strings.erase("menu.options")
	assert_eq(UiText.t("menu.options"), "OPÇÕES", "chave faltando cai no pt_BR")
	assert_eq(UiText.t("chave.que.nao.existe"), "chave.que.nao.existe")
	assert_eq(UiText.localized_path(DIR + "floresta_pt_BR.json"), DIR + "floresta_en.json")
	assert_eq(UiText.localized_path(DIR + "sem_arquivo_pt_BR.json"), DIR + "sem_arquivo_pt_BR.json", "sem en: pt_BR")
	UiText.load_locale(UiText.DEFAULT_LOCALE)
	assert_eq(UiText.t("menu.campaign"), "CAMPANHA")
	assert_eq(UiText.localized_path(DIR + "floresta_pt_BR.json"), DIR + "floresta_pt_BR.json")
	assert_true(UiSettings.available_locales().has("en"), "seletor oferece o inglês")


func test_game_texts_follow_locale() -> void:
	UiText.load_locale("en")
	var it := Interactions.load_file()
	assert_eq(it.lines("inicio")[0], "Great. Road's closed.", "falas em inglês")
	assert_eq(it.sign_text("placa:ruas.rua_tilias"), "Linden Street", "placas em inglês")
	assert_false(ReadingState.load_docs().is_empty(), "documentos carregam em inglês")
	UiText.load_locale(UiText.DEFAULT_LOCALE)
	var pt := Interactions.load_file()
	assert_eq(pt.lines("inicio")[0], "Ótimo. Estrada fechada.")
	assert_eq(pt.sign_text("placa:ruas.rua_tilias"), "Rua das Tílias")
