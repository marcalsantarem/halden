# BRF-012 — AG03 — T-006 Validação do M1 e roteiro do dono
**Leia:** `docs/agentes/AG03_qa.md`; `modo_trabalho/Validacao.md`; `docs/roadmap.md` (M1); `docs/design/combate-turnos.md`; `docs/decisoes.md` (7, 8, 10–14, 18); `docs/tecnico.md`; `docs/backlog.md`. **Regra:** respostas curtas; sem commit/push/branches.
**Conferir (decisões do marco):** combate híbrido (10) no mesmo cenário; sem tempo por rodada (12); acerto em 3 cores sem número (13: firme ≥75, incerto 50–74, difícil <50); derrubado some (14); sala de teste genérica (7); toque básico (8); sprites 32×48 (18).
**Pendências conhecidas, para classificar (não redescobrir):** infectados deslizam pelas paredes (sem navegação); sinalizador e "segurar CURA" no celular não existem; não há objeto interagível na sala; colapsado e estágio 1 fora da sala; só direção "baixo" nos sprites; "M" da fonte 3×5 parece "N"; tela "gire o aparelho" pequena; área segura com entalhe não testada.
**Fazer:**
(1) Rodar `scripts/test.sh` **uma vez** e anotar o total; `scripts/build_web.sh`; tamanho de `build/web/`.
(2) Jogar o build web servido localmente com Playwright em 1280×720 (mouse/teclado) e 844×390 e 390×844 (toque emulado): exploração, lanterna, corrida e fôlego, ondas de som, cada tipo de início de encontro, cada ação do turno, agarrão, reforços, fim do encontro, morte e reinício, emboscada no escuro.
(3) Capturas em `docs/qa/m1/` (as essenciais, PNG) e relatório `docs/qa/qa-M1.md`: veredito, achados com arquivo:linha, classificação das pendências (bloqueia / ressalva / adiar), números (testes, tamanho do build) e **roteiro curto para o dono** jogar no PC e no celular em https://halden-game.netlify.app (10 passos no máximo).
**Permitido:** `docs/qa/`, `tests/qa/`; scripts temporários em `/tmp/claude-0/s/096661945774/scratchpad/t006/`. **Proibido:** todo o resto.
**Pronto quando:** relatório e capturas escritos.
**Entrega:** até 8 linhas: veredito, total de testes, achados principais, o que não foi verificado.
