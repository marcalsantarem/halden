# BRF-055 — AG03 — T-054 Validação do M3 (fechamento do marco)
**Leia:** `docs/agentes/AG03_qa.md`; `modo_trabalho/Validacao.md`; `docs/roadmap.md` (M3); `docs/qa/qa-M2.md` (ressalvas baixas G2…); `docs/decisoes.md` (32–35); `docs/arte.md`, `docs/arte-kit-iso.md`; `docs/backlog.md` (M3). **Regra:** respostas curtas; sem commit/push/branches.
**Conferir:** menu SALA DE TESTE / CAMPANHA e MENU de volta (T-055; nada de 2D sobrando); CAMPANHA com estrada, deslizamento, estacionamento, lanchonete e motel acessíveis, colisão, profundidade, parede semitransparente, luz (T-052); personagens 48×48 com sombra do jogo (T-050) e arte final com todas as animações tocando em jogo (T-053, T-056: correr, mirar, tiro, recarga, golpe, empurrão, cura, dano, morte; infectado alerta, bote, agarrão, atordoado, morte); exportação do Aseprite documentada (`scripts/art/iso/LEIA-ME.md`; sem Aseprite aqui, só conferir coerência); ressalvas baixas do M2 que ainda existem.
**Fazer:**
(1) Rodar `./scripts/test.sh` **uma vez** (regra 18) e anotar o total; `./scripts/build_web.sh`; tamanho de `build/web/`.
(2) Jogar o build web servido localmente com Playwright em 1280×720 (mouse/teclado), 844×390 e iPhone deitado emulado (toque): SALA DE TESTE (encontro, turno com pistola e pé de cabra, agarrão, morte → CONTINUAR) e CAMPANHA (andar por tudo, entrar nos prédios, lanterna, MENU).
(3) Criar `docs/qa/qa-M3.md`: veredito (passa / passa com ressalvas / não passa), achados com arquivo:linha, números, roteiro curto de teste para o dono. Capturas essenciais em `docs/qa/m3/`.
**Permitido:** `docs/qa/`. **Proibido:** todo o resto (não corrija código; relate).
**Pronto quando:** relatório com veredito e roteiro.
**Entrega:** até 5 linhas.
