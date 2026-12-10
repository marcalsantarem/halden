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
	_act(sim, n, data_supply(sim), "Ato I, pé de cabra primeiro", {melee_first = true})
	_act(sim, n, data_supply(sim), "Ato I, atira em tudo (golpe/empurrão se agarrado)", {})
	quit(0)


func _header() -> void:
	print("| Cenário | Vitória % | Morte % | Vida perdida | Balas | Golpes | Contra-ataques | Rodadas (máx) |")
	print("|---|---|---|---|---|---|---|---|")


func _row(label: String, r: Dictionary) -> void:
	print("| %s | %.1f | %.1f | %.1f | %.2f (máx %d) | %.2f | %.2f | %.2f (%d) |" % [label, r.win_pct, r.dead_pct,
		r.hp_lost, r.shots, r.shots_max, r.swings, r.counters, r.rounds, r.rounds_max])


func data_supply(sim) -> Dictionary:
	return sim.data["supply_act1"]


func _act(sim, n: int, supply: Dictionary, label: String, extra: Dictionary) -> void:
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
		var r: Dictionary = sim.run_act(ACT1_PLAN, supply, 65, extra)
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
	print("\n## %s (%d encontros, %d inimigos; suprimento %s)\n" % [label, ACT1_PLAN.size(), 9, str(supply)])
	print("- Chega ao fim: %.1f%% · morte por encontro: %s" % [100.0 * win / f, str(dead_at)])
	print("- Munição acaba em algum encontro: %.1f%%" % [100.0 * dry / f])
	print("- Média por execução: balas %.1f · golpes %.1f · curas usadas %.2f · vida perdida %.1f" % [shots / f,
		swings / f, heals / f, hp_lost / f])
	print("- Quem chega ao fim sobra com: balas %.1f · curativos %.2f · kits %.2f" % [ammo / fin, bandage / fin, medkit / fin])
