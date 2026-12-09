# BRF-007 — AG04 — T-003 Regras do combate por turnos em GDScript
**Leia:** `docs/agentes/AG04_sistemas.md`; sua proposta `docs/design/combate-turnos.md`; `docs/decisoes.md` (10–14); `docs/tecnico.md` (testes). **Regra:** respostas curtas; sem commit/push/branches.
**Decisões do dono:** 12 (sem tempo por rodada), 13 (chance em 3 cores: firme, incerto, difícil — sem número), 14 (derrubado some). O AG01 trabalha em paralelo na sala de teste (T-004) e vai usar o seu código.
**Contrato com o AG01** (nomes fixos; você pode acrescentar, não renomear):
- `src/systems/combat_rules.gd` — `class_name CombatRules`, só funções `static`, sem nós nem cena (lógica pura e testável):
  - `const BAND_NEAR := 0`, `BAND_MID := 1`, `BAND_FAR := 2`; `static func band(dist_px: float) -> int` (−1 acima de 200 px).
  - `static func encounter_start(player_lit: bool, player_running: bool, enemy_unseen: bool, enemy_alert: bool) -> StringName` → `&"contact"`, `&"ambush"` ou `&"surprise"`.
  - `static func hit_chance(band: int, aimed: bool, aim_level: int, target_dark: bool, shaky: bool) -> int` e `static func hit_tier(chance: int) -> StringName` → `&"firm"`, `&"uncertain"`, `&"hard"` (você define os limites).
  - `static func roll_hit(chance: int, rng: RandomNumberGenerator) -> bool`; `static func damage(weapon: Dictionary, band: int) -> int`.
  - `static func enemy_intent(enemy: Dictionary, dist_px: float, ctx: Dictionary, rng: RandomNumberGenerator) -> Dictionary` → `{action: StringName, move_px: float}`; ações: `&"advance"`, `&"attack"`, `&"grab"`, `&"hesitate"`, `&"scream"`, `&"leap_back"`, `&"sit"` (estágio 1 acalmado), `&"idle"`. `ctx` traz o que o padrão precisar (rodada, agitação, atordoado, barulho mais alto etc.; documente as chaves).
  - `static func quiet_lose_track(band: int, rng: RandomNumberGenerator) -> bool`; `static func can_flee(near_count: int, stamina: int) -> bool`; `static func calm_step(agitation: int, action: StringName) -> int`.
- `src/systems/combat_data.gd` — `class_name CombatData`; `static func load_default() -> Dictionary` lê `data/combate_ato1.json` (jogador, revólver, empurrão, curativo, kit, e os inimigos comum, corredor, agachado, em incubação, colapsado), com os números da seção 11 e os padrões da seção 5.
**Fazer:** os dois arquivos acima, o JSON, e testes em `tests/systems/test_combat_rules.gd` cobrindo faixas, início de encontro, acerto (inclusive limites 5–95%), cores, dano a Perto, cada padrão de inimigo (com RNG de semente fixa), ficar quieto, fugir e calmaria. Comentários curtos em pt-BR; identificadores em inglês.
**Permitido:** `src/systems/`, `data/`, `tests/systems/`, `docs/design/combate-turnos.md` (só para registrar desvios). **Proibido:** `src/match/`, `src/ui/`, `src/core/`, `project.godot` e o resto.
**Pronto quando:** `scripts/test.sh` verde com a contagem impressa e os testes novos incluídos.
**Entrega:** até 8 linhas: API final, limites das 3 cores, contagem de testes, desvios da proposta, o que não foi verificado.
