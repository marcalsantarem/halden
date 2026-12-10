# Arte gerada pelo dono

Quando a arte é feita pelo dono numa IA de imagem, o fluxo é este.

## Fluxo

1. **Prompts:** o AG08 (Arte) escreve os prompts em `docs/arte-prompts.md`, numerados, com o nome do arquivo esperado, o fundo (branco ou magenta) e o estado "a gerar".
2. **O dono gera e envia** as imagens no chat, uma ou várias por mensagem, com o nome do arquivo.
3. **O líder guarda** cada original em `art-source/raw/<pasta>/<nome>.png` (convertendo para PNG se vier em outro formato) e faz commit na hora. Se a imagem não chegou ao disco, pede para reenviar.
4. **Lotes:** o AG08 processa na esteira (`scripts/lib/assets.mjs`, manifesto `scripts/assets-manifest.json`): recorte, fundo, contorno, clareamento quando some no chão, atlas. Liga a arte no jogo no lugar do placeholder e tira capturas.
5. **Aprovação:** o líder manda as capturas ao dono. Ajustes de visual (clarear, girar, sentido) são do dono e viram decisão.
6. O AG08 marca o prompt como "processado". A task de arte fica "em andamento" até o último lote.

## Regras

- Originais nunca são alterados; todo ajuste é parâmetro da esteira.
- O jogo funciona sem a arte (placeholders), então as outras tasks não esperam por ela.
- Capturas na resolução dos aparelhos alvo (360×640 e 390×844).
