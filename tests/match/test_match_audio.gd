extends "res://tests/test_case.gd"
## T-110: regras dos sons da partida (MatchAudio) e ids no manifesto do AG08.

const MANIFEST := "res://assets/audio/sons.json"
## Ids que a partida toca.
const USED_IDS := ["passo_terra", "passo_asfalto", "passo_madeira", "respirar_ferido", "dano_jogador",
	"morte_jogador", "tiro_pistola", "recarga_pistola", "pistola_vazia", "golpe_pe_de_cabra", "empurrao",
	"infectado_gemido", "infectado_alerta", "infectado_ataque", "infectado_dano", "infectado_morte",
	"ferido_fala", "porta_abrir", "porta_trancada", "forcar", "item_pegar", "documento_abrir", "salvar",
	"bau", "amb_floresta", "amb_vento", "amb_chuva", "amb_noite", "amb_interior", "musica_tensao"]


func test_surface_by_floor_piece() -> void:
	assert_eq(MatchAudio.surface_for("chao_asfalto_faixa_x"), "asfalto")
	assert_eq(MatchAudio.surface_for("chao_calcada"), "asfalto")
	assert_eq(MatchAudio.surface_for("chao_assoalho_escuro", true), "madeira")
	assert_eq(MatchAudio.surface_for("chao_motel_carpete"), "madeira")
	assert_eq(MatchAudio.surface_for("chao_lama_trilha"), "terra")
	assert_eq(MatchAudio.surface_for("chao_cascalho_sulco_x"), "terra")
	assert_eq(MatchAudio.surface_for("", true), "madeira", "interior sem peça")
	assert_eq(MatchAudio.surface_for(""), "terra")
	assert_eq(MatchAudio.step_id("asfalto"), "passo_asfalto")


func test_floor_at_reads_map() -> void:
	var m := WorldMap.load_file()
	var c: Dictionary = m.floor_cells[0]
	assert_eq(m.floor_at(c["pos"] + Vector2(3, 3)), String(c["peca"]))
	assert_eq(m.floor_at(Vector2(-500, -500)), "")
	var kinds := {}
	for f in m.floor_cells:
		kinds[MatchAudio.surface_for(String(f["peca"]))] = true
	assert_true(kinds.has("asfalto") and kinds.has("terra"), "prólogo tem estrada e mata: %s" % [kinds.keys()])


func test_ambient_by_map() -> void:
	assert_eq(MatchAudio.ambient_for("prologo", false, true), "amb_chuva")
	assert_eq(MatchAudio.ambient_for("floresta", false, false), "amb_floresta")
	assert_eq(MatchAudio.ambient_for("ruas", false, false), "amb_vento")
	assert_eq(MatchAudio.ambient_for("motel", true, true), "amb_interior")
	assert_eq(MatchAudio.ambient_for("", false, true), "amb_noite")


func _ids(list: Array) -> Array:
	return list.map(func(s): return s[0])


func test_player_action_sounds() -> void:
	var e := Node2D.new()
	e.position = Vector2(50, 0)
	var shot := {actor = &"player", action = &"shoot", ok = true, target = e, hit = true}
	assert_eq(_ids(MatchAudio.action_sounds(shot, Vector2.ZERO)), ["tiro_pistola", "infectado_dano"])
	var s: Array = MatchAudio.action_sounds(shot, Vector2(1, 2))
	assert_eq(s[0][1], Vector2(1, 2), "tiro posicional no jogador")
	assert_eq(s[1][1], Vector2(50, 0), "dano no infectado")
	shot.downed = true
	assert_eq(_ids(MatchAudio.action_sounds(shot, Vector2.ZERO)), ["tiro_pistola"], "morte vem do downed")
	assert_eq(_ids(MatchAudio.action_sounds({actor = &"player", action = &"shoot", ok = true, dry = true}, Vector2.ZERO)), ["pistola_vazia"])
	assert_eq(_ids(MatchAudio.action_sounds({actor = &"player", action = &"shoot", ok = true, melee = true, target = e, hit = false}, Vector2.ZERO)), ["golpe_pe_de_cabra"])
	assert_eq(_ids(MatchAudio.action_sounds({actor = &"player", action = &"reload", ok = true}, Vector2.ZERO)), ["recarga_pistola"])
	assert_eq(_ids(MatchAudio.action_sounds({actor = &"player", action = &"push", ok = true}, Vector2.ZERO)), ["empurrao"])
	assert_eq(_ids(MatchAudio.action_sounds({actor = &"player", action = &"shoot", ok = false}, Vector2.ZERO)), [], "indisponível")
	e.free()


func test_enemy_action_sounds() -> void:
	var e := Node2D.new()
	e.position = Vector2(7, 9)
	var s: Array = MatchAudio.action_sounds({actor = e, action = &"attack", hit = true}, Vector2.ZERO)
	assert_eq(_ids(s), ["infectado_ataque"])
	assert_eq(s[0][1], Vector2(7, 9))
	assert_eq(_ids(MatchAudio.action_sounds({actor = e, action = &"advance"}, Vector2.ZERO)), [])
	e.free()


func test_explore_and_interaction_sounds() -> void:
	assert_eq(MatchAudio.explore_shot_sound(&"shot"), "tiro_pistola")
	assert_eq(MatchAudio.explore_shot_sound(&"reload"), "recarga_pistola")
	assert_eq(MatchAudio.explore_shot_sound(&"dry"), "pistola_vazia")
	assert_eq(MatchAudio.explore_shot_sound(&"encounter"), "")
	assert_eq(MatchAudio.interaction_sound(&"item", true, {}), "item_pegar")
	assert_eq(MatchAudio.interaction_sound(&"item", false, {}), "")
	assert_eq(MatchAudio.interaction_sound(&"documento", false, {"document": &"d1"}), "documento_abrir")
	assert_eq(MatchAudio.interaction_sound(&"bau", false, {}), "bau")
	assert_eq(MatchAudio.interaction_sound(&"salvar", false, {"event": &"save"}), "salvar")
	assert_eq(MatchAudio.interaction_sound(&"salvar", false, {"event": &""}), "", "em luta não salva")
	assert_eq(MatchAudio.interaction_sound(&"forcar", false, {"event": &"force"}), "forcar")
	assert_eq(MatchAudio.interaction_sound(&"forcar", false, {"event": &""}), "porta_trancada")
	assert_eq(MatchAudio.interaction_sound(&"fala", false, {}, "porta_trancada"), "porta_trancada")
	assert_eq(MatchAudio.interaction_sound(&"fala", false, {}, "placa"), "")


func test_room_attaches_match_audio() -> void:
	var main: Node = load("res://src/core/campanha.tscn").instantiate()
	var world: Node = main.get_node("Campaign")
	var m := MatchAudio.attach(world)
	assert_eq(world.get_node_or_null("MatchAudio"), m)
	assert_true(load("res://src/match/test_room.gd").source_code.contains("MatchAudio.attach(self)"), "TestRoom liga no _ready")
	main.free()


func test_used_ids_in_manifest_when_present() -> void:
	if not FileAccess.file_exists(MANIFEST):
		return  # AG08 (T-109) ainda não gerou: o Audio fica em silêncio
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	assert_true(data is Dictionary, "manifesto válido")
	if not data is Dictionary:
		return
	for id in USED_IDS:
		assert_true(data.has(id), "id no manifesto: " + id)


## T-121 (L1): sair da partida (pausa -> MENU INICIAL ou fim do Ato I) não corta a música do título.
func test_exit_keeps_title_music() -> void:
	var a: Node = preload("res://src/core/audio.gd").new()
	# Pausa -> MENU INICIAL: partida com tensão e ambiente; sai; o menu liga a música; o timer dispara.
	a.set_ambient("amb_chuva")
	a.set_music("musica_tensao")
	MatchAudio.stop_match_music(a)
	assert_eq(a.music_id, "", "tensão para ao sair")
	a.set_music("musica_menu")
	MatchAudio.settle_loops(a, false)
	assert_eq(a.music_id, "musica_menu", "título segue tocando")
	assert_eq(a.ambient_id, "", "ambiente da partida para")
	# Fim do Ato I: a tela final liga musica_menu antes de a partida sair.
	a.set_ambient("amb_chuva")
	a.set_music("musica_menu")
	MatchAudio.stop_match_music(a)
	MatchAudio.settle_loops(a, false)
	assert_eq(a.music_id, "musica_menu", "música do fim do Ato I fica")
	assert_eq(a.ambient_id, "", "ambiente para")
	# Troca de mapa: outra partida na árvore mantém o ambiente.
	a.set_ambient("amb_vento")
	MatchAudio.settle_loops(a, true)
	assert_eq(a.ambient_id, "amb_vento", "troca de mapa sem corte")
	# Tensão ainda ligada quando o timer dispara: para.
	a.set_music("musica_tensao")
	MatchAudio.settle_loops(a, false)
	assert_eq(a.music_id, "", "tensão para no menu")
	a.free()
