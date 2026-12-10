# BRF-004 — AG08 — T-008 Amostra de sprites gerados por script
**Leia:** `docs/agentes/AG08_arte.md`; `docs/gdd.md` 1.1, 8 (inteira); `docs/roteiro.md` 1.4, 2.2, 4.1, 7.1. Referência de tom opcional: as funções `paintChar`, `paintEater` e as paletas `PAL_*`/`ZSKIN` em `<scratchpad>/prototipo-original/game.js` (protótipo do dono; só leitura). **Regra:** respostas curtas; sem commit/push/branches.
**Objetivo:** o dono quer **ver se o formato de geração por script agrada** antes de seguirmos. Qualidade visual é o critério principal.
**Fazer:** em `<scratchpad>/amostra-sprites/`:
(1) Script Python (Pillow) `gerar.py`, determinístico, com paleta única (~32 cores, fria e úmida; vermelho só em sangue e olhos).
(2) **Protagonista** 24×32: parado e caminhada de 4 quadros em baixo, cima e direita (esquerda espelhada); com e sem revólver na mão (braço à parte, como no GDD 8.2, pode ser simplificado).
(3) **Infectado comum** 24×32 com 2 variações de roupa por troca de paleta (morador e uniforme de posto ou hospital), parado e caminhada; olhos vermelhos.
(4) **Tiles 16×16** em 3/4: asfalto molhado, terra/lama, grama, piso da lanchonete, parede (topo escuro + face com escorridos e rodapé), porta, balcão, um carro abandonado (objeto maior), poste, árvore com copa.
(5) **Cena de prévia** (~400×216, a resolução interna do jogo): estacionamento da lanchonete à noite com o protagonista, 1 infectado, carro, parede da lanchonete; escuridão por cima com o cone da lanterna e uma luz de poste (pode ser simulado no script). Salvar também ampliada ×4 sem suavização.
(6) Saídas: folhas de sprites PNG + JSON (formato simples, quadros e tags), prévias ampliadas ×6 dos personagens e dos tiles, GIF animado ampliado da caminhada do protagonista e do infectado. Todas as prévias em `<scratchpad>/amostra-sprites/previa/`.
(7) Conferir visualmente as prévias (abra as imagens) e corrigir o que estiver feio antes de entregar.
`<scratchpad>` = `/tmp/claude-0/s/096661945774/scratchpad`.
**Permitido:** só `<scratchpad>/amostra-sprites/`. **Proibido:** o repositório `/home/user/halden` inteiro, `<scratchpad>/prototipo-turnos/` (outro agente trabalhando nele) e `<scratchpad>/prototipo-original/` (só leitura).
**Pronto quando:** as prévias existem, foram conferidas visualmente e seguem o GDD 8.2.
**Entrega:** até 8 linhas: o que gerou, caminhos das 3 a 5 prévias mais representativas, limitações da geração por script, o que poderia melhorar com retoque manual.
