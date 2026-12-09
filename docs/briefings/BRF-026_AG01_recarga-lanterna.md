# BRF-026 — AG01 — T-034 Recarga automática e origem da lanterna (pedido do dono)
**Leia:** `docs/agentes/AG01_gameplay.md`; `src/match/player.gd`, `turn_controller.gd`, luz da lanterna (`light_textures.gd`, `light_config.gd`); sprites `assets/sprites/protagonista_32x48.png/.json` (abra a imagem para achar a lanterna na mão em cada direção). **Regra:** respostas curtas; sem commit/push/branches.
**Fazer:**
(1) Atirar com o tambor vazio e munição na reserva **recarrega** (em vez de clique seco), na exploração e no turno (simples e clássico; no turno gasta a vez como a recarga normal). Clique seco só com tambor e reserva vazios.
(2) A luz da lanterna hoje parece sair do pé do personagem. Ajustar a origem do facho (e da sombra/cone) para a mão com a lanterna, de acordo com a direção (frente, costas, perfil esq./dir.), com offsets por direção em `data/luz.json` para ajuste fácil.
Testes para (1) e para os offsets de (2).
**Permitido:** `src/match/`, `data/luz.json`, `tests/match/`. **Proibido:** `src/ui/`, o resto.
**Pronto quando:** `./scripts/test.sh` passa; capturas 844×390 do facho nas 4 direções em `/tmp/claude-0/s/096661945774/scratchpad/t034/`.
**Entrega:** até 5 linhas.
