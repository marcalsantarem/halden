# BRF-030 — AG03 — T-038 Validação final do M1 (fechamento do marco)
**Leia:** `docs/agentes/AG03_qa.md`; `modo_trabalho/Validacao.md`; `docs/roadmap.md` (M1); `docs/qa/qa-M1.md` (validação anterior, ressalvas A1–A5); `docs/decisoes.md` (7–26, em especial 10–14, 18–20, 25, 26); `docs/design/combate-turnos.md` e `combate-simplificado.md`; `docs/tecnico.md`; `docs/backlog.md` (M1). **Regra:** respostas curtas; sem commit/push/branches.
**Conferir:** escopo do M1 cumprido; ressalvas A1–A5 corrigidas (T-014, T-015, T-016); 3 direções (T-019); iluminação (T-020, `data/luz.json`); tela cheia (T-021, decisão 20); PWA (T-031) e área segura do iPhone (T-037); recarga automática e lanterna na mão (T-034, T-036); combate a 180 px e câmera 0.8 (T-035); **combate clássico como padrão** e simplificado acessível por MODO/F3 (decisão 26).
**Fazer:**
(1) Rodar `./scripts/test.sh` **uma vez** (regra 18) e anotar o total; `./scripts/build_web.sh`; tamanho de `build/web/`.
(2) Jogar o build web servido localmente com Playwright em 1280×720 (mouse/teclado), 844×390 e iPhone deitado emulado (toque): exploração, lanterna, corrida, som, início de encontro, ações do turno no clássico, agarrão, fuga, morte, recarga automática; trocar para o simplificado uma vez e voltar.
(3) Atualizar `docs/qa/qa-M1.md` com a seção "Validação final": veredito (passa / passa com ressalvas / não passa), achados com arquivo:linha, o que fica para o M2, números (testes, build). Capturas essenciais em `docs/qa/m1/final/`.
**Permitido:** `docs/qa/`. **Proibido:** todo o resto (não corrija código; relate).
**Pronto quando:** relatório atualizado com veredito.
**Entrega:** até 5 linhas.
