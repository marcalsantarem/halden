extends SceneTree
## Simulador sem tela (T-027): scripts/simular.sh [N] [semente]. Imprime tabelas em Markdown.

const CombatSim := preload("res://src/systems/sim/combat_sim.gd")

## Encontros do Ato I (combate-turnos.md seção 11): posto (1 incubação por roteiro, 2 comuns)
## e ruas (5 comuns e 1 corredor). Posto: o homem perde o controle (agitação 3) e só há a faca.
const ACT1_PLAN := [
	{enemies = ["incubating"], opts = {agitation = 3, no_calm = true}},
	{enemies = ["common", "common"], revolver = true},
	{enemies = ["common"]},
	{enemies = ["common", "common"]},
	{enemies = ["common", "runner"]},
	{enemies = ["common"]},
]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 1000
	var seed_value := int(args[1]) if args.size() > 1 else 20261210
	var sim := CombatSim.new({}, seed_value)
	var full := {loaded = 6, reserve = 30, bandage = 3, medkit = 1}
	var scenarios := [
		["1 comum", ["common"], full, {}],
		["2 comuns", ["common", "common"], full, {}],
		["comum + corredor", ["common", "runner"], full, {}],
		["só faca × 1 comum", ["common"], {}, {}],
		["só faca × incubação (posto: agitação 3, sem calma)", ["incubating"], {}, {agitation = 3, no_calm = true}],
		["incubação (agitação 2), sem atacar", ["incubating"], full, {spare_stage1 = true}],
		["2 comuns, agarrado atira à queima-roupa", ["common", "common"], full, {shoot_grabber = true}],
		["revólver 6 balas × 1 comum", ["common"], {loaded = 6}, {}],
		["revólver 6 balas × 2 comuns", ["common", "common"], {loaded = 6}, {}],
	]
	print("# Simulação — N=%d, semente %d\n" % [n, seed_value])
	print("| Cenário | Vitória % | Morte % | Vida perdida | Balas | Curas | Rodadas (máx) |")
	print("|---|---|---|---|---|---|---|")
	for s in scenarios:
		var r: Dictionary = sim.batch(n, s[1], s[2], s[3])
		print("| %s | %.1f | %.1f | %.1f | %.2f (máx %d) | %.2f | %.2f (%d) |" % [s[0], r.win_pct, r.dead_pct,
			r.hp_lost, r.shots, r.shots_max, r.heals, r.rounds, r.rounds_max])
	_act(sim, n, data_supply(sim), "Ato I, atira em tudo (empurra se agarrado)", {})
	_act(sim, n, data_supply(sim), "Ato I, atira em tudo (queima-roupa se agarrado)", {shoot_grabber = true})
	quit(0)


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
	var f := float(n)
	var fin := float(maxi(finished, 1))
	print("\n## %s (%d encontros, %d inimigos; suprimento %s)\n" % [label, ACT1_PLAN.size(), 9, str(supply)])
	print("- Chega ao fim: %.1f%% · morte por encontro: %s" % [100.0 * win / f, str(dead_at)])
	print("- Munição acaba em algum encontro: %.1f%%" % [100.0 * dry / f])
	print("- Média por execução: balas %.1f · curas usadas %.2f · vida perdida %.1f" % [shots / f, heals / f, hp_lost / f])
	print("- Quem chega ao fim sobra com: balas %.1f · curativos %.2f · kits %.2f" % [ammo / fin, bandage / fin, medkit / fin])
