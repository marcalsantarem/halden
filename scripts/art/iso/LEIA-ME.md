# Personagens isométricos por script (T-046, T-050, T-053; decisões 33 e 35)

`gerar_iso.py` gera, só por código (Python + Pillow + numpy), a arte final do protagonista e do infectado comum, com todas as animações de `docs/arte.md` (seção "Isométrico", 4). O dono não desenha: só roda o modelo no Aseprite e exporta.

## Como rodar
`python3 -I scripts/art/iso/gerar_iso.py [--saida <pasta>] [--modelos <pasta>|nao] [--previa <pasta>]`
- Grava `assets/sprites/iso/protagonista_iso_48x48.png/.json` e `infectado_comum_iso_48x48.png/.json` (o jogo já usa) e, em seguida, os modelos `art-source/iso/protagonista_iso.lua`, `infectado_comum_iso.lua` e `homem_ferido_iso.lua` (chama `gerar_modelos_iso.py`).
- `--previa <pasta>`: folha ×4, um GIF ×4 por animação e direção, e as 8 direções por animação (PNG e GIF).
- Determinístico: mesma entrada, mesma saída (~30 s).
- Avisa se um quadro encosta na borda e para se algum quadro cobrir a sombra do pé.

## Formato (igual ao do `exportar_iso.lua`)
- Quadro 48×48, pé em (24, 46), no slice `pe` do JSON (o jogo lê ali, `SpriteSheet.foot_of`); folha em grade de 16 colunas, por linhas (T-090: nenhum lado acima de 8192 px, limite do WebGL; `COLS` e `MAX_SIDE` em `gerar_iso.py`).
- PNG indexado com a paleta do modelo (0 transparente, contorno, rampas, cores extras, 3 cores de guia).
- JSON "json-array" do Aseprite, texto idêntico ao exportado pelo dono (mesma versão no `meta`); tags `<anim>_<d>`, `d` em `s, se, e, ne, n`, na ordem do modelo; `"repeat": "1"` nas que tocam uma vez.
- **Sem sombra**: o jogo desenha a elipse no pé (`IsoActorView`, decisão 33).
- Protagonista: 11 animações, 170 quadros. Infectado: 8 animações, 125 quadros. Lista e tempos em `PROTAGONIST_ANIMS` e `INFECTED_ANIMS`.
- Homem ferido (T-084, estágio 1, frentista): 11 animações, 185 quadros (`FERIDO_ANIMS`): `idle` (sentado encostado, apertando o braço), `fala` (sentado, gesticula), `levantar`, `walk`, `alert`, `attack`, `grab`, `hit`, `stun`, `death`, `idle_em_pe` (T-089: parado em pé, curvado, a mão boa aperta o braço; respiração curta com pontada de dor). Mais humano que o comum (postura quase ereta, olhos e pele de gente); atadura e sangue no braço esquerdo só com a cor `sangue` do cenário (`5a201b`, decisão 45). Sentado, o corpo cobre o pé: `idle`, `fala` e `levantar` não passam pela checagem da sombra.
- `--personagem protagonista|infectado|ferido|todos` (padrão `todos`). Os modelos `.lua` dos três (incl. `art-source/iso/homem_ferido_iso.lua`, T-089) são regravados das folhas em disco.

## Direções e espelho
- `d` é a direção da tela para onde o personagem olha: `s` de frente para a câmera, `e` perfil direito, `n` de costas; `se` e `ne` a 45° no chão (inclinação 2:1 na tela).
- `sw`, `w` e `nw` **não estão na folha**: o jogo usa `se`, `e` e `ne` com `flip_h = true` (a lanterna troca de mão; o corpo morto cai para o outro lado).

## Como é feito
- Câmera ortográfica elevada 30°; personagem de elipsoides, cápsulas e caixas arredondadas presos a um esqueleto: quadril, tronco (inclina, torce, tomba), cabeça (acena), braços e pernas com IK de dois ossos. Renderizado por ray marching.
- Cada animação é uma lista de poses (`protagonist_pose`, `infected_pose`): passo, inclinação, mãos, item na mão. Inclinado para o fundo da cena, o personagem dobra os joelhos até a cabeça caber no quadro (`DIPS`).
- Itens: lanterna (sempre), pistola (`aim`, `shoot`, `reload`), pé de cabra (`melee`). O clarão do tiro é luz do jogo.
- Morte: o corpo tomba para uma diagonal do chão (`FALL_DIR`) e fica deitado na diagonal da tela, dentro do quadro.
- Cores só das rampas das paletas do 2D, pela luz (alto à esquerda). Luz de borda: a silhueta do lado da luz sobe um tom (lê no chão escuro); o lado oposto desce um. Contorno externo e bordas internas em `1a1814`.
- Decalques (olhos, sangue, boca) só aparecem se visíveis. Olhos do infectado em `a3201a`/`ef4a3a` (`Infected.EYE_COLORS`); vermelho só em sangue e olhos.
- Para ajustar, mude as poses ou as medidas do personagem (x direita, y frente, z cima, em pixels) e rode de novo.

## Modelos e exportação (passo do dono)
- `gerar_modelos_iso.py`: lê as folhas de `assets/sprites/iso/` (só leitura) e gera os `.lua`; já é chamado por `gerar_iso.py`. Rodado no Aseprite, o `.lua` cria o sprite 48×48 com a arte pronta, guia, tags, tempos, slice `pe` e grade.
- `exportar_iso.lua`: exporta o sprite aberto (sem as camadas `_*`) para `assets/sprites/iso/`. Dá a mesma folha que `gerar_iso.py` gravou.
1. No Aseprite, rode `protagonista_iso` (ou `infectado_comum_iso`) e salve em `art-source/iso/protagonista_iso_48x48.aseprite`.
2. Rode `exportar_iso`.
- Guia: `docs/arte.md`, seção "Isométrico".

## Cenário (T-066)
`gerar_cenario_iso.py` gera o kit de cenário iso v2 (chão, decalques, paredes, telhados, objetos, vegetação) em `assets/tiles/iso/` + `kit_iso.json`, a paleta `.gpl` em `art-source/iso/tiles/` e, com `--previa <pasta>`, as montagens. Escala, convenções e lista de peças: `docs/arte-kit-iso.md`.
