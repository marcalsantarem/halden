# BRF-023 — AG04 — T-032 Proposta de combate simplificado
**Leia:** `docs/agentes/AG04_sistemas.md`; `docs/design/combate-turnos.md` (atual); `docs/decisoes.md` (10–14); `docs/gdd.md` 4; código atual em `src/systems/combat_rules.gd`, `src/match/turn_controller.gd`, `src/ui/game_ui.gd` (só para saber o que existe). **Regra:** respostas curtas; sem commit/push/branches.
**Contexto:** o dono jogou o protótipo e achou o combate confuso em tudo: entrada no turno, ações demais, distância e alvo (anéis, cores), intenção do inimigo, ordem das ações e HP do inimigo invisível. Quer ver um exemplo simplificado antes de decidir.
**Fazer:** criar `docs/design/combate-simplificado.md` (curto, até ~2 páginas), propondo:
(1) Entrada/saída do turno com aviso claro ("COMBATE!") e congelamento.
(2) Ordem visível: fila de retratos (quem age agora e depois).
(3) Barra de HP sobre cada infectado.
(4) No máximo 4 ações: Atacar, Empurrar, Item, Fugir. Diga o que acontece com mirar, recuar, quieto, etc. (fundir, virar automático ou sair).
(5) Alvo por toque/clique no infectado, destaque claro; anéis de distância saem (como a distância passa a pesar, se pesar).
(6) Intenção do inimigo: ícone + 1 palavra sobre a cabeça.
(7) Feedback: números de dano subindo, texto curto do resultado.
(8) Tabela "o que muda no código": regras (`combat_rules`/`turn_controller`) × UI × dados, reaproveitando o máximo; e o plano da T-033 (protótipo com alternância entre combate atual e novo na sala de teste), dividido entre AG01 e AG02, sem arquivos em comum se possível.
(9) Esboço ASCII de uma tela de turno em 844×390 deitado.
**Permitido:** `docs/design/combate-simplificado.md`. **Proibido:** todo o resto.
**Pronto quando:** o arquivo cobre os itens 1–9.
**Entrega:** até 5 linhas.
