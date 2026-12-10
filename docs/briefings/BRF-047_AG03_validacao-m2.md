# BRF-047 — AG03 — T-030 Validação do M2 (fechamento do marco)
**Leia:** `docs/agentes/AG03_qa.md`; `modo_trabalho/Validacao.md`; `docs/roadmap.md` (M2); `docs/qa/qa-M1.md` (ressalvas que passaram para o M2); `docs/decisoes.md` (20–32); `docs/gdd.md` 1.1; `docs/backlog.md` (M2). **Regra:** respostas curtas; sem commit/push/branches. Outros agentes (AG08) trabalham em paralelo em `scripts/art/`, `assets/` e `docs/arte/`; ignore.
**Conferir:** escopo do M2: cura por itens (T-022), corpo a corpo pé de cabra/faca (T-023, decisão 29), checkpoint automático e CONTINUAR/RECOMEÇAR (T-024), infectados contornam paredes (T-025), armas por ato e pistola (T-043, decisão 28), troca de arma livre (decisão 27), simulador por arma (T-042, munição Ato I = 36, decisão 31), SEM ARMA (T-044), RECAR. só com arma de fogo (T-028), menu 2D/ISOMÉTRICO e botão MENU (T-047), sala iso completa (T-045, T-046, T-048; decisão 32), GDD 1.1 (T-029) sem contradição com o jogo.
**Fazer:**
(1) Rodar `./scripts/test.sh` **uma vez** (regra 18) e anotar o total; `./scripts/build_web.sh`; tamanho de `build/web/`.
(2) Jogar o build web servido localmente com Playwright em 1280×720 (mouse/teclado), 844×390 e iPhone deitado emulado (toque), nos **dois modos do menu**, priorizando o iso: exploração, lanterna, controle relativo à tela, encontro, turno clássico com pistola e com pé de cabra, cura, morte → CONTINUAR, MENU → volta ao menu.
(3) Criar `docs/qa/qa-M2.md`: veredito (passa / passa com ressalvas / não passa), achados com arquivo:linha, números (testes, build), e um **roteiro curto de teste para o dono** (passos no celular e no PC). Capturas essenciais em `docs/qa/m2/`.
**Permitido:** `docs/qa/`. **Proibido:** todo o resto (não corrija código; relate).
**Pronto quando:** relatório com veredito e roteiro.
**Entrega:** até 5 linhas.
