# BRF-013 — AG08 — T-013 Prompts das vistas de costas e lado (protagonista e infectado)
**Leia:** `docs/agentes/AG08_arte.md`; `modo_trabalho/Arte_dono.md` (fluxo de prompts); `docs/decisoes.md` (16–18); `docs/gdd.md` 8.1–8.2; as referências `art-source/raw/referencias/protagonista_ref_01.png` e `infectado_comum_ref_01.png` (abra as imagens). **Regra:** respostas curtas; sem commit/push/branches.
**Objetivo:** o dono vai gerar numa IA de imagem as vistas que faltam, **no mesmo estilo e com o mesmo personagem** das referências, para você transformar depois em scripts Lua.
**Fazer:** criar `docs/arte-prompts.md` (numerado, com nome do arquivo esperado, fundo e estado "a gerar"), com:
(1) Para cada personagem: um prompt de **folha de personagem** (frente, costas e perfil direito na mesma imagem, alinhados, mesma escala, pose neutra parada) e, como alternativa, prompts separados de **costas** e **perfil direito**.
(2) Descrição detalhada e fixa de cada personagem (roupa, cores, acessórios, cabelo, objetos nas mãos) copiada da referência, para manter consistência; mesma câmera (visto de cima em 3/4), pixel art detalhada com contorno escuro, iluminação neutra, **fundo magenta liso #FF00FF**, sem sombra no chão, sem texto, corpo inteiro, imagem quadrada.
(3) Um prompt opcional por personagem com **2 poses de caminhada de perfil** (passo aberto e passo cruzado), que ajuda a animação.
(4) Dicas curtas para o dono: anexar a imagem de referência na IA se ela permitir, gerar várias e escolher, nomear os arquivos como indicado.
Prompts em inglês (funcionam melhor nas IAs), explicações em pt-BR.
**Permitido:** `docs/arte-prompts.md`. **Proibido:** todo o resto (o AG03 está validando o jogo agora).
**Pronto quando:** o arquivo cobre os itens 1–4 para os dois personagens.
**Entrega:** até 5 linhas.
