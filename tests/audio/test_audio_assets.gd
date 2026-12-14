extends "res://tests/test_case.gd"
## Sons gerados por script (T-109): manifesto assets/audio/sons.json e os WAV que ele aponta.

const MANIFEST := "res://assets/audio/sons.json"
const BUSES := ["efeitos", "ambiente", "musica", "ui"]
const REQUIRED := [
	"passo_terra", "passo_asfalto", "passo_madeira", "respirar_ferido", "dano_jogador", "morte_jogador",
	"tiro_pistola", "recarga_pistola", "pistola_vazia", "golpe_pe_de_cabra", "empurrao",
	"infectado_gemido", "infectado_alerta", "infectado_ataque", "infectado_dano", "infectado_morte",
	"ferido_fala",
	"porta_abrir", "porta_trancada", "forcar", "item_pegar", "documento_abrir", "salvar", "bau",
	"ui_mover", "ui_confirmar", "ui_voltar",
	"amb_floresta", "amb_vento", "amb_chuva", "amb_noite", "amb_interior",
	"musica_menu", "musica_tensao",
]
const MUST_LOOP := [
	"infectado_gemido", "amb_floresta", "amb_vento", "amb_chuva", "amb_noite", "amb_interior",
	"musica_menu", "musica_tensao",
]
## Duração em segundos [mín, máx] por barramento.
const DURATION := {
	"efeitos": [0.03, 4.0], "ui": [0.03, 0.5], "ambiente": [6.0, 30.0], "musica": [12.0, 90.0],
}


func _manifest() -> Dictionary:
	var text := FileAccess.get_file_as_string(MANIFEST)
	var data = JSON.parse_string(text)
	return data if data is Dictionary else {}


func _files(entry: Dictionary) -> Array:
	return entry.get("variacoes", [entry.get("arquivo", "")])


## Lê o WAV cru: {channels, bits, rate, frames, peak, rms}.
func _read_wav(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "RIFF":
		return {}
	f.get_32()
	if f.get_buffer(4).get_string_from_ascii() != "WAVE":
		return {}
	var info := {}
	while f.get_position() + 8 <= f.get_length():
		var id := f.get_buffer(4).get_string_from_ascii()
		var size := f.get_32()
		var next := f.get_position() + size + (size & 1)
		if id == "fmt ":
			f.get_16()
			info["channels"] = f.get_16()
			info["rate"] = f.get_32()
			f.get_32()
			f.get_16()
			info["bits"] = f.get_16()
		elif id == "data":
			var buf := f.get_buffer(size)
			var n := size / 2
			var peak := 0.0
			var sum := 0.0
			for i in range(0, n, 4):  # amostra 1 de cada 4: basta para pico e RMS
				var v := float(buf.decode_s16(i * 2)) / 32768.0
				peak = maxf(peak, absf(v))
				sum += v * v
			info["frames"] = n
			info["peak"] = peak
			info["rms"] = sqrt(sum / maxf(1.0, ceilf(n / 4.0)))
		f.seek(next)
	return info


func test_manifest_valid() -> void:
	var m := _manifest()
	assert_false(m.is_empty(), "sons.json não leu")
	for id in REQUIRED:
		assert_true(m.has(id), "falta id " + id)
	for id in m:
		var e: Dictionary = m[id]
		assert_eq(e.get("arquivo"), "res://assets/audio/%s.wav" % id, id)
		assert_true(e.get("barramento") in BUSES, "%s: barramento %s" % [id, e.get("barramento")])
		assert_true(typeof(e.get("volume_db")) == TYPE_FLOAT, id + ": volume_db")
		assert_true(float(e.get("volume_db", 99.0)) >= -30.0 and float(e.get("volume_db", 99.0)) <= 6.0,
				id + ": volume_db fora de [-30, 6]")
		assert_true(typeof(e.get("loop")) == TYPE_BOOL, id + ": loop")
		if e.has("variacoes"):
			assert_true(e["variacoes"].size() >= 2, id + ": variações")
			assert_eq(e["variacoes"][0], e["arquivo"], id + ": 1ª variação é o arquivo")


func test_footsteps_have_variations() -> void:
	var m := _manifest()
	for id in ["passo_terra", "passo_asfalto", "passo_madeira"]:
		var n: int = m.get(id, {}).get("variacoes", []).size()
		assert_true(n >= 2 and n <= 3, "%s: %d variações" % [id, n])


func test_loops_and_buses() -> void:
	var m := _manifest()
	for id in MUST_LOOP:
		assert_true(m.get(id, {}).get("loop", false), id + " deve ser loop")
	for id in m:
		var bus: String = m[id]["barramento"]
		if id.begins_with("amb_"):
			assert_eq(bus, "ambiente", id)
		elif id.begins_with("musica_"):
			assert_eq(bus, "musica", id)
		elif id.begins_with("ui_"):
			assert_eq(bus, "ui", id)


func test_files_exist_and_import() -> void:
	var m := _manifest()
	for id in m:
		for path in _files(m[id]):
			assert_true(FileAccess.file_exists(path), "não existe " + path)
			var s = load(path)
			assert_true(s is AudioStreamWAV, "não importou " + path)
			if s is AudioStreamWAV:
				var loops: bool = s.loop_mode != AudioStreamWAV.LOOP_DISABLED
				assert_eq(loops, bool(m[id]["loop"]), path + ": loop do import")


func test_duration_and_level() -> void:
	var m := _manifest()
	for id in m:
		var lim: Array = DURATION[m[id]["barramento"]]
		for path in _files(m[id]):
			var w := _read_wav(path)
			if w.is_empty():
				failures.append("WAV ilegível " + path)
				continue
			assert_eq(w["channels"], 1, path + ": mono")
			assert_eq(w["bits"], 16, path + ": 16-bit")
			assert_true(w["rate"] in [22050, 44100], path + ": taxa")
			var dur: float = float(w["frames"]) / w["rate"]
			assert_true(dur >= lim[0] and dur <= lim[1], "%s: %.2f s fora de %s" % [path, dur, str(lim)])
			assert_true(w["peak"] <= 0.995, "%s: pico %.3f (clipa)" % [path, w["peak"]])
			assert_true(w["peak"] >= 0.2, "%s: pico %.3f (baixo demais)" % [path, w["peak"]])
			assert_true(w["rms"] >= 0.01, "%s: quase mudo" % path)
