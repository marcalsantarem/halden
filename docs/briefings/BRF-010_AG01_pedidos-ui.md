# BRF-010 — AG01 — T-011 Pedidos da UI à partida e ataque pelo toque
**Leia:** `docs/agentes/AG01_gameplay.md`; `docs/design/combate-turnos.md` 1 (ataque surpresa), 2 (Item), 5 (intenção), 10; `src/match/turn_controller.gd`, `src/match/player.gd`, `src/match/test_room.gd`; em `src/ui/`, só o necessário para achar onde a UI hoje contorna a falta dessas APIs. **Regra:** respostas curtas; sem commit/push/branches.
**Contexto:** a T-005 (AG02, já concluída) pediu à partida: (a) `intent_for(e) -> Dictionary` no `TurnController` (hoje a UI chama `CombatRules.enemy_intent` por conta própria, o que pode divergir do que o inimigo faz de fato e consome RNG); (b) escolher o item em `do_action(&"item", ...)` (hoje 1–3 e Q dão a mesma cura automática); (c) saber se há algo para interagir perto (para acender o USAR na exploração); (d) o `Player` aceitar mira vinda de fora (hoje a UI chama `aim_at` depois do Player no quadro).
**Fazer:**
(1) As quatro APIs acima, com a intenção calculada **uma vez por rodada** e usada tanto para mostrar quanto para agir; item por id (`&"bandage"`, `&"medkit"`), curativo antes de kit no padrão.
(2) Celular: atirar pelo joystick direito na exploração (empurrar além da metade, GDD 3) e tocar num infectado na exploração para mirar nele/ataque surpresa.
(3) Ligar a UI às APIs novas com a **menor mudança possível** em `src/ui/` (o AG02 não está trabalhando agora): trocar o contorno da intenção, os itens 1–3/Q, o acender do USAR e a mira externa.
(4) Testes em `tests/match/` (e ajuste dos de `tests/ui/` se a troca pedir).
**Permitido:** `src/match/`, `tests/match/`, `src/ui/` e `tests/ui/` (só para o item 3), ações novas no Input Map do `project.godot`. **Proibido:** `src/systems/`, `data/`, `src/core/`, `docs/`, `scripts/art/` (o AG08 trabalha lá).
**Pronto quando:** `scripts/test.sh` verde com contagem; build web gerado; capturas Playwright (toque emulado 844×390) do tiro pelo joystick e do toque no infectado em `/tmp/claude-0/s/096661945774/scratchpad/t011/`.
**Entrega:** até 8 linhas: APIs finais, o que mudou na UI, contagem de testes, capturas, o que não foi verificado.
