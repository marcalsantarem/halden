extends SceneTree
## Simulador sem tela (T-027): scripts/simular.sh [N] [semente]. Imprime tabelas em Markdown.

const CombatSim := preload("res://src/systems/sim/combat_sim.gd")

## Encontros do Ato I (combate-turnos.md seção 11): posto (1 incubação por roteiro, 2 comuns)
## e ruas (5 comuns e 1 corredor). Posto: o homem perde o controle (agitação 3) e só há o pé de
## cabra (achado na Floresta; a pistola vem depois, no Posto).
const ACT1_PLAN := [
	{enemies = ["incubating"], opts = {agitation = 3, no_calm = true}},
	{enemies = ["common", "common"], pistol = true},
	{enemies = ["common"]},
	{enemies = ["common", "common"]},
	{enemies = ["common", "runner"]},
	{enemies = ["common"]},
]

## Ato I como está no jogo (M6, T-115): floresta sem luta (pé de cabra); posto: o ferido (agitação 3,
## só pé de cabra) e o curativo do caixa; ruas: pistola com 7 balas (decisão 57), grupo de 3 comuns
## no marco "grupo", depois as casas e os pátios (gain) e os outros 7 comuns na ordem do mapa
## (oeste → leste; comum_7 e comum_8 juntos); igreja: 4 balas e o kit, sem luta. 36 balas, 3
## curativos e 1 kit (decisão 61). Suprimento inicial: só as 7 balas da pistola.
const ACT1_M6_PLAN := [
	{enemies = ["ferido"], opts = {no_calm = true}},  # posto
	{enemies = ["common", "common", "common"], pistol = true, gain = {bandage = 1}},  # grupo
	{enemies = ["common"], gain = {ammo = 3}},  # Aldin → comum_6
	{enemies = ["common"], gain = {ammo = 3}},  # Varga → comum_5
	{enemies = ["common"], gain = {ammo = 6, bandage = 2}},  # Holm, Strand → comum_4
	{enemies = ["common", "common"], gain = {ammo = 6}},  # Fenwick → comum_7 + comum_8
	{enemies = ["common"], gain = {ammo = 7}},  # Quill, Dunn → comum_9
	{enemies = ["common"]},  # comum_10, perto da igreja
	{enemies = [], gain = {ammo = 4, medkit = 1}},  # sacristia
]
## Quem contorna (GDD: "ainda não dá para matar todos"): passa agachado pelo grupo e por metade
## das ruas; luta só com comum_6, comum_4, comum_7 + comum_8 e comum_10.
const ACT1_M6_SNEAK := [
	{enemies = ["ferido"], opts = {no_calm = true}},
	{enemies = [], pistol = true, gain = {bandage = 1}},
	{enemies = ["common"], gain = {ammo = 3}},
	{enemies = [], gain = {ammo = 3}},
	{enemies = ["common"], gain = {ammo = 6, bandage = 2}},
	{enemies = ["common", "common"], gain = {ammo = 6}},
	{enemies = [], gain = {ammo = 7}},
	{enemies = ["common"]},
	{enemies = [], gain = {ammo = 4, medkit = 1}},
]
const M6_SUPPLY := {ammo = 7, weapons = {crowbar = "forest"}}

## Armas de atos futuros (decisão 28): só números propostos (T-042), fora do JSON do jogo.
## burst: balas por ataque (cada uma sorteia o acerto).
const PROPOSED := {
	"rifle": {damage = 30, near_multiplier = 1.0, capacity = 5, reload_per_round = 1, range_px = 200,
		noise_px = 260, knockback_px = 24, ammo_cost = 1},
	"smg": {damage = 15, near_multiplier = 1.0, burst = 3, capacity = 30, reload_per_round = 30,
		range_px = 200, noise_px = 300, knockback_px = 8, ammo_cost = 1},
	"magnum": {damage = 50, near_multiplier = 1.0, capacity = 6, reload_per_round = 3, range_px = 200,
		noise_px = 300, knockback_px = 40, ammo_cost = 1},
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 1000
	var seed_value := int(args[1]) if args.size() > 1 else 20261210
	var sim := CombatSim.new({}, seed_value)
	var data: Dictionary = sim.data.duplicate(true)
	for id in PROPOSED:
		data["weapons"][id] = PROPOSED[id]
	var fut := CombatSim.new(data, seed_value)
	var full := {loaded = 6, reserve = 30, bandage = 3, medkit = 1}
	print("# Simulação — N=%d, semente %d\n" % [n, seed_value])
	print("## Por arma (sem curas; arma branca sozinha, ou arma de fogo sozinha com 1 pente + 30)\n")
	_header()
	var bar := {gun = "", melee = "crowbar"}
	var knife := {gun = "", melee = "knife"}
	var mf := {melee_first = true}
	for row in [
		["pé de cabra × 1 comum", sim, ["common"], bar, mf],
		["pé de cabra × 2 comuns", sim, ["common", "common"], bar, mf],
		["faca × 1 comum", sim, ["common"], knife, mf],
		["faca × 2 comuns", sim, ["common", "common"], knife, mf],
		["pistola × 1 comum", sim, ["common"], {loaded = 6, reserve = 30, melee = ""}, {}],
		["pistola × 2 comuns", sim, ["common", "common"], {loaded = 6, reserve = 30, melee = ""}, {}],
		["rifle (proposta) × 1 comum", fut, ["common"], {loaded = 5, reserve = 30, gun = "rifle", melee = ""}, {}],
		["rifle (proposta) × 2 comuns", fut, ["common", "common"], {loaded = 5, reserve = 30, gun = "rifle", melee = ""}, {}],
		["metralhadora (proposta) × 1 comum", fut, ["common"], {loaded = 30, reserve = 30, gun = "smg", melee = ""}, {}],
		["metralhadora (proposta) × 2 comuns", fut, ["common", "common"], {loaded = 30, reserve = 30, gun = "smg", melee = ""}, {}],
		["magnum (proposta) × 1 comum", fut, ["common"], {loaded = 6, reserve = 30, gun = "magnum", melee = ""}, {}],
		["magnum (proposta) × 2 comuns", fut, ["common", "common"], {loaded = 6, reserve = 30, gun = "magnum", melee = ""}, {}],
	]:
		_row(row[0], row[1].batch(n, row[2], row[3], row[4]))
	print("\n## Outros encontros (recursos cheios: 6 + 30 balas, 3 curativos, 1 kit)\n")
	_header()
	var full_bar := full.merged({melee = "crowbar"})
	for row in [
		["1 comum, pistola + pé de cabra (pé de cabra primeiro)", ["common"], full_bar, mf],
		["2 comuns, pistola + pé de cabra (pé de cabra primeiro)", ["common", "common"], full_bar, mf],
		["2 comuns, atira primeiro", ["common", "common"], full_bar, {}],
		["comum + corredor (pé de cabra primeiro)", ["common", "runner"], full_bar, mf],
		["pé de cabra × incubação (posto: agitação 3, sem calma)", ["incubating"], bar, {agitation = 3, no_calm = true, melee_first = true}],
		["incubação (agitação 2), sem atacar", ["incubating"], full, {spare_stage1 = true}],
		["2 comuns, agarrado atira à queima-roupa", ["common", "common"], full_bar, {shoot_grabber = true}],
		["pistola 6 balas × 2 comuns", ["common", "common"], {loaded = 6, melee = ""}, {}],
	]:
		_row(row[0], sim.batch(n, row[1], row[2], row[3]))
	print("\n## Grupo das ruas (M6): 3 comuns com a pistola da viatura (7 balas) e o pé de cabra\n")
	_header()
	var car := {loaded = 6, reserve = 1, bandage = 1, melee = "crowbar"}
	_row("3 comuns, pé de cabra primeiro", sim.batch(n, ["common", "common", "common"], car, mf))
	_row("3 comuns, atira primeiro", sim.batch(n, ["common", "common", "common"], car, {}))
	_act(sim, n, data_supply(sim), "Ato I (plano T-042), pé de cabra primeiro", {melee_first = true})
	_act(sim, n, data_supply(sim), "Ato I (plano T-042), atira em tudo (golpe/empurrão se agarrado)", {})
	_act(sim, n, M6_SUPPLY, "Ato I do jogo (M6), luta com todos, pé de cabra primeiro", {melee_first = true},
			ACT1_M6_PLAN)
	_act(sim, n, M6_SUPPLY, "Ato I do jogo (M6), luta com todos, atira em tudo", {}, ACT1_M6_PLAN)
	_act(sim, n, M6_SUPPLY, "Ato I do jogo (M6), contorna o grupo e metade, pé de cabra primeiro",
			{melee_first = true}, ACT1_M6_SNEAK)
	_act(sim, n, M6_SUPPLY, "Ato I do jogo (M6), contorna o grupo e metade, atira em tudo", {}, ACT1_M6_SNEAK)
	_knife_act2(n, seed_value)
	quit(0)


## T-132: faca de cozinha do Ato II (data/combate_ato2.json por cima do Ato I). De dia: alvo iluminado.
## "Surpresa": o jogador chega a Perto de um comum que não está alerta e abre com o golpe de surpresa.
func _knife_act2(n: int, seed_value: int) -> void:
	var s2 := CombatSim.new(CombatData.load_act2(), seed_value)
	var k := {gun = "", melee = "knife"}
	var bar := {gun = "", melee = "crowbar"}
	var gun := {loaded = 6, reserve = 6, melee = ""}
	var mf := {melee_first = true}
	var sur := {melee_first = true, surprise = true}
	var three := ["common", "common", "common"]
	print("\n## Faca de cozinha (Ato II, T-132): arma sozinha, sem curas, de dia\n")
	_header()
	for row in [
		["faca × 1 comum, contato", ["common"], k, mf],
		["faca × 1 comum, golpe de surpresa", ["common"], k, sur],
		["pé de cabra × 1 comum", ["common"], bar, mf],
		["pistola (6 + 6) × 1 comum", ["common"], gun, {}],
		["faca × 3 comuns, surpresa (os outros colados)", three, k, sur],
		["faca × 3 comuns, surpresa (os outros a 180 px)", three, k, sur.merged({others_px = 180})],
		["pé de cabra × 3 comuns", three, bar, mf],
		["pistola (6 + 6) × 3 comuns", three, gun, {}],
	]:
		_row(row[0], s2.batch(n, row[1], row[2], row[3]))
	print("\n## Faca no Ato II com o que sobra do Ato I (6 + 12 balas, 2 curativos)\n")
	_header()
	var kit := {loaded = 6, reserve = 12, bandage = 2}
	for row in [
		["3 comuns, pistola + pé de cabra, atira primeiro", three, kit.merged({melee = "crowbar"}), {}],
		["3 comuns, surpresa com a faca e depois atira", three, kit.merged({melee = "knife"}), {surprise = true}],
		["1 comum, surpresa com a faca (branca primeiro)", ["common"], kit.merged({melee = "knife"}), sur],
	]:
		_row(row[0], s2.batch(n, row[1], row[2], row[3]))
	var solos := []
	for i in 5:
		solos.append({enemies = ["common"], pistol = i == 0})
	var supply := {ammo = 18, bandage = 2}
	_act(s2, n, supply, "M9: 5 comuns sozinhos, faca com surpresa", sur, solos)
	_act(s2, n, supply.merged({weapons = {crowbar = "forest"}}), "M9: 5 comuns sozinhos, pé de cabra primeiro",
			mf, solos)
	_act(s2, n, supply, "M9: 5 comuns sozinhos, atira em tudo", {}, solos)


func _header() -> void:
	print("| Cenário | Vitória % | Morte % | Vida perdida | Balas | Golpes | Contra-ataques | Rodadas (máx) |")
	print("|---|---|---|---|---|---|---|---|")


func _row(label: String, r: Dictionary) -> void:
	print("| %s | %.1f | %.1f | %.1f | %.2f (máx %d) | %.2f | %.2f | %.2f (%d) |" % [label, r.win_pct, r.dead_pct,
		r.hp_lost, r.shots, r.shots_max, r.swings, r.counters, r.rounds, r.rounds_max])


func data_supply(sim) -> Dictionary:
	return sim.data["supply_act1"]


func _act(sim, n: int, supply: Dictionary, label: String, extra: Dictionary, plan: Array = ACT1_PLAN) -> void:
	var win := 0
	var dead_at := {}
	var dry := 0
	var ammo := 0.0
	var shots := 0.0
	var heals := 0.0
	var bandage := 0.0
	var medkit := 0.0
	var hp_lost := 0.0
	var swings := 0.0
	var finished := 0
	for i in n:
		var r: Dictionary = sim.run_act(plan, supply, 65, extra)
		if r.result == &"win":
			win += 1
			finished += 1
			ammo += r.ammo_left
			bandage += r.bandage_left
			medkit += r.medkit_left
		else:
			dead_at[r.encounters] = int(dead_at.get(r.encounters, 0)) + 1
		if r.dry_at > 0:
			dry += 1
		shots += r.shots
		heals += r.heals
		hp_lost += r.hp_lost
		swings += r.swings
	var f := float(n)
	var fin := float(maxi(finished, 1))
	var foes := 0
	var fights := 0
	for step in plan:
		foes += (step["enemies"] as Array).size()
		fights += 1 if not (step["enemies"] as Array).is_empty() else 0
	print("\n## %s (%d encontros, %d inimigos; suprimento %s)\n" % [label, fights, foes, str(supply)])
	print("- Chega ao fim: %.1f%% · morte por encontro: %s" % [100.0 * win / f, str(dead_at)])
	print("- Munição acaba em algum encontro: %.1f%%" % [100.0 * dry / f])
	print("- Média por execução: balas %.1f · golpes %.1f · curas usadas %.2f · vida perdida %.1f" % [shots / f,
		swings / f, heals / f, hp_lost / f])
	print("- Quem chega ao fim sobra com: balas %.1f · curativos %.2f · kits %.2f" % [ammo / fin, bandage / fin, medkit / fin])
