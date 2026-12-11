# BRF-088 — T-092 (AG01): toque que fecha a fala vira ação na luta

Contexto: `docs/qa/qa-M5.md`, achado J5. No toque, a 1ª vez da luta com o ferido começa na RODADA 2 com 80 de vida (no PC: rodada 1, 90). O toque que fecha "Ei... calma. Calma!" vale como ação na luta que abre ao fechar a fala (`src/match/campaign_enemies.gd:166`).

Fazer: o toque/clique que fecha uma leitura não pode chegar à luta (nem a outra ação do jogo) no mesmo gesto. Corrigir na origem, valendo para PC e toque. Teste cobrindo.

Pronto quando: `--import` sem erro, `./scripts/test.sh` verde. Sem git.
