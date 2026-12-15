# Kit de cenário iso v2: estrada, lanchonete, motel e deslizamento (T-066)

Substitui o kit v1 (T-051, reprovado; decisão 37). Peças mais detalhadas, escala maior em relação ao personagem e muitos objetos, no estilo das referências do dono (só estilo; arte original). Gerador: `scripts/art/iso/gerar_cenario_iso.py` (o v1 `gerar_tiles_iso.py` saiu). Saída: `assets/tiles/iso/` (um PNG por peça + `kit_iso.json`, mesmo formato do v1). Paleta para o Aseprite: `art-source/iso/tiles/paleta_estrada_lanchonete_motel.gpl`.

## 1. Escala (proposta para aprovação do dono)

Base: personagem 32×48 em quadro 48×48 tem ~47 px de altura (~1,75 m) → **1 m ≈ 27 px de altura**.

| Item | v1 | **v2** | Relação com o personagem |
|---|---|---|---|
| Tile do chão / célula | 32×16 / 16 px | **32×16 / 16 px (mantido)** | célula ≈ 0,6 m; personagem ≈ 1 célula de largura |
| Andar | 64 px | **76 px** | 1,6 personagem |
| Vão da porta | 52 px | **58 px** (1 célula de largura) | 1,23 personagem (folga de ~11 px) |
| Motel (fachada) | 64 px, 1 andar | **152 px, 2 andares** + telhado (beiral 156, cumeeira 184) | 3,2 personagens |
| Lanchonete (fachada) | 64 px | **98 px** (laje em 86 + platibanda) | 2,1 personagens |
| Carro | 6×2 células, altura 30 | **7×3 células** (112×48 px do mundo ≈ 4,2×1,8 m), altura 37–40 | comprimento na tela ≈ 125 px ≈ **2,6 personagens** |
| Passarela | — | 3 células de fundo, piso em 76, guarda-corpo até 104 | guarda-corpo ≈ 1 m |
| Escada | — | 7×2 células, 14 degraus de 8×5,4 px | sobe um andar |
| Poste de madeira / sódio | — / 100 | 178 / 114 | 3,8 / 2,4 personagens |
| Pinheiros / árvores | — | 80–150 / 88–104 px | 1,7–3,2 personagens |

**Tile 32×16 mantido (decisão 33)**: a grade do protótipo, os mapas (`data/mundo/*.json`), a colisão e os testes continuam valendo. A escala nova vem da altura das paredes e do tamanho dos objetos em células, não do tile. O detalhe a mais do chão vem de variações por tile e de **decalques** (rachaduras, poças, remendos, lama, lixo) que cobrem várias células e quebram a repetição. Alternativa avaliada e não recomendada: tile 64×32 (célula de 32 px = 1,2 m): dobra o detalhe do chão mas muda a grade, os mapas e os testes e não resolve a queixa (prédios e carros pequenos perto do personagem).

## 2. Convenções

- **Projeção:** a de `IsoMath` — mundo (x, y) → tela (x − y, (x + y) / 2); altura z sobe z px.
- **Âncora:** pixel da imagem onde cai o canto (0, 0) do mundo da área da peça. No jogo: `position = IsoMath.to_screen(origem)`, `offset = -âncora`. A imagem inclui o losango das células (e o que sai delas: beiral, copa, fios).
- **Orientação:** `_x` = comprimento ao longo do x do mundo (desce para a direita na tela); `_y` = girada. Textos (letreiros, placas, cavalete) são espelhados na `_y` para ler da esquerda para a direita. Frente dos carros em +L (lado da câmera); a escada sobe para +L.
- **Paredes:** como no v1 (bloco fino na borda de trás da célula, espessura 4; `_ext` frente, `_int` fundo; `canto_*` fecha o encontro). Novas: `janela_quebrada` e, na lanchonete, `tabuas` (janela tapada). Motel `_ext` tem os 2 andares na mesma peça (porta sobre porta, janela sobre janela); `_int` tem 1 andar (corte).
- **Camadas** (GDD 8.3): `chao`, **`decoracao`** (decalques planos, z 0; desenhar logo acima do chão), `parede`, `objeto`, **`telhado`** (some quando o jogador entra no prédio), `sobreposicao` (letreiros, fios). Campos novos no manifesto: `elevacao` (z da base: telhados, letreiro sobre a laje, itens sobre o balcão), `escala`, `camadas`, `parede.altura` por estilo.
- **Ordem nas prévias:** ordenação topológica pelas caixas 3D (x, y, z) de cada peça — telhado (z ≥ topo da parede) vai depois das paredes; decalques logo após o chão.
- **Luz:** do alto à esquerda; tampa e face +y no tom da rampa, face +x um tom abaixo. Sem sombra projetada (a luz é do jogo).
- **Paleta:** **40 cores** (v1: 32): asfalto 5, concreto 4, terra 4, verde 6, creme 4, marrom 4, azul 3, vidro 3, âmbar 3, laranja 2, branco, contorno. Acima das ~32 do GDD 8.2 para dar textura (asfalto, madeira clara, telhado, vegetação); **pede aprovação**. **Sem vermelho**: néons/letreiros em âmbar **apagado** (vermelho aceso só com aprovação, não usado); a picape do deslizamento é bege e a do estacionamento verde.
- **Textos:** fonte 3×5 própria, em português: `MOTEL`, `VAGAS`, `LANCHONETE`, `ESTRADA FECHADA`, `GELO`, `COLA`, `60`, `TRILHA DE SERVIÇO` / `ASHFORD 9 KM` (T-060; `Ç` com cedilha desenhada à parte) (letreiros pendentes na decisão 33 — confirmar).
- **Manifesto** `kit_iso.json`: por peça, `arquivo`, `tamanho`, `ancora`, `celulas` (já giradas no `_y`), `altura` (z máximo), `caixa_mundo` (x0, y0, x1, y1 relativo à âncora), `camada`, `prioridade`, `solido`, `elevacao`/`sobre` quando houver.

## 3. Lista de peças

P1 = o cenário precisa; P2 = variedade. Células e âncora da versão `_x` (a `_y` tem células trocadas). Todos os nomes do v1 continuam (a CAMPANHA v1 carrega sem erro até a T-067).

| Camada | Peça | Or. | Tamanho | Âncora | Células | Altura | Sól. | Prior. | Descrição |
|---|---|---|---|---|---|---|---|---|---|
| chao | `chao_asfalto_a` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Asfalto |
| chao | `chao_asfalto_b` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Asfalto com rachadura |
| chao | `chao_asfalto_c` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Asfalto com remendo |
| chao | `chao_asfalto_d` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Asfalto com poça |
| chao | `chao_asfalto_e` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P2 | Asfalto com mancha de óleo |
| chao | `chao_asfalto_f` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P2 | Asfalto sujo de lama |
| chao | `chao_asfalto_faixa` | x/y | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Faixa central amarela dupla (contínua) |
| chao | `chao_asfalto_faixa_trac` | x/y | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Faixa central amarela tracejada |
| chao | `chao_asfalto_borda` | x/y | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Linha branca contínua da borda |
| chao | `chao_asfalto_vaga` | x/y | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Linha de vaga do estacionamento |
| chao | `chao_calcada` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Calçada de placas de concreto |
| chao | `chao_calcada_b` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Calçada trincada e manchada |
| chao | `chao_calcada_meiofio` | x/y | 32×16 | (16, 0) | 1×1 | 0 | n | P2 | Calçada com meio-fio (borda de baixo) |
| chao | `chao_grama` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Grama |
| chao | `chao_grama_b` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Grama com capim seco |
| chao | `chao_grama_c` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P2 | Grama falhada com florzinhas |
| chao | `chao_terra` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Terra |
| chao | `chao_terra_b` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Terra com pedrinhas |
| chao | `chao_lama` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Lama molhada |
| chao | `chao_lama_trilha` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P2 | Lama com marcas de pneu |
| chao | `chao_cascalho` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Cascalho |
| chao | `chao_cascalho_b` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P2 | Cascalho com mato |
| chao | `chao_lanchonete` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Piso xadrez da lanchonete |
| chao | `chao_motel_carpete` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Carpete do quarto do motel |
| decoracao | `decal_rachadura_a` | - | 96×48 | (48, 0) | 3×3 | 0 | n | P1 | Rachadura grande ramificada |
| decoracao | `decal_rachadura_b` | - | 64×32 | (32, 0) | 2×2 | 0 | n | P1 | Rachadura média |
| decoracao | `decal_poca_a` | - | 80×40 | (32, 0) | 3×2 | 0 | n | P1 | Poça d'água |
| decoracao | `decal_poca_b` | - | 64×32 | (32, 0) | 2×2 | 0 | n | P1 | Poça pequena |
| decoracao | `decal_remendo` | - | 80×40 | (32, 0) | 3×2 | 0 | n | P1 | Remendo de asfalto |
| decoracao | `decal_oleo` | - | 64×32 | (32, 0) | 2×2 | 0 | n | P1 | Mancha de óleo |
| decoracao | `decal_lama_a` | - | 128×64 | (64, 0) | 4×4 | 0 | n | P1 | Lama espalhada (deslizamento, carros) |
| decoracao | `decal_lama_b` | - | 80×40 | (32, 0) | 3×2 | 0 | n | P1 | Lama espalhada pequena |
| decoracao | `decal_terra` | - | 64×32 | (32, 0) | 2×2 | 0 | n | P1 | Terra solta sobre o asfalto |
| decoracao | `decal_lixo_a` | - | 64×32 | (32, 0) | 2×2 | 0 | n | P1 | Lixo espalhado |
| decoracao | `decal_lixo_b` | - | 96×48 | (48, 0) | 3×3 | 0 | n | P1 | Lixo espalhado (mais) |
| decoracao | `decal_folhas` | - | 64×32 | (32, 0) | 2×2 | 0 | n | P2 | Folhas secas |
| decoracao | `decal_galhos` | - | 96×48 | (48, 0) | 3×3 | 0 | n | P1 | Galhos quebrados |
| parede | `parede_motel_ext_lisa` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P1 | Parede motel lisa, face frente (fachada) |
| parede | `parede_motel_ext_porta` | x/y | 32×168 | (16, 152) | 1×1 | 152 | n | P1 | Parede motel porta, face frente (fachada) |
| parede | `parede_motel_ext_janela` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P1 | Parede motel janela, face frente (fachada) |
| parede | `parede_motel_ext_janela_quebrada` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P2 | Parede motel janela quebrada, face frente (fachada) |
| parede | `canto_motel_ext` | - | 32×168 | (16, 152) | 1×1 | 152 | s | P1 | Pilar de canto externo (fecha frente + lateral) |
| parede | `parede_motel_int_lisa` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Parede motel lisa, face fundo (interior) |
| parede | `parede_motel_int_porta` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P1 | Parede motel porta, face fundo (interior) |
| parede | `parede_motel_int_janela` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Parede motel janela, face fundo (interior) |
| parede | `parede_lanchonete_ext_lisa` | x/y | 32×114 | (16, 98) | 1×1 | 98 | s | P1 | Parede lanchonete lisa, face frente (fachada) |
| parede | `parede_lanchonete_ext_porta` | x/y | 32×114 | (16, 98) | 1×1 | 98 | n | P1 | Parede lanchonete porta, face frente (fachada) |
| parede | `parede_lanchonete_ext_janela` | x/y | 32×114 | (16, 98) | 1×1 | 98 | s | P1 | Parede lanchonete janela, face frente (fachada) |
| parede | `parede_lanchonete_ext_janela_quebrada` | x/y | 32×114 | (16, 98) | 1×1 | 98 | s | P2 | Parede lanchonete janela quebrada, face frente (fachada) |
| parede | `parede_lanchonete_ext_tabuas` | x/y | 32×114 | (16, 98) | 1×1 | 98 | s | P2 | Parede lanchonete tabuas, face frente (fachada) |
| parede | `canto_lanchonete_ext` | - | 32×114 | (16, 98) | 1×1 | 98 | s | P1 | Pilar de canto externo (fecha frente + lateral) |
| parede | `parede_lanchonete_int_lisa` | x/y | 32×100 | (16, 84) | 1×1 | 84 | s | P1 | Parede lanchonete lisa, face fundo (interior) |
| parede | `parede_lanchonete_int_porta` | x/y | 32×100 | (16, 84) | 1×1 | 84 | n | P1 | Parede lanchonete porta, face fundo (interior) |
| parede | `parede_lanchonete_int_janela` | x/y | 32×100 | (16, 84) | 1×1 | 84 | s | P1 | Parede lanchonete janela, face fundo (interior) |
| telhado | `telhado_motel` | x/y | 128×217 | (104, 161) | 1×6 | 184 | n | P1 | Telhado do motel (módulo de 1 célula) |
| telhado | `telhado_motel_fim` | x/y | 128×217 | (104, 161) | 1×6 | 184 | n | P1 | Telhado do motel, ponta com oitão (vai na última célula) |
| telhado | `telhado_lanchonete` | - | 32×102 | (16, 86) | 1×1 | 86 | n | P1 | Laje da lanchonete (manta e brita) |
| telhado | `telhado_lanchonete_b` | - | 32×102 | (16, 86) | 1×1 | 86 | n | P2 | Laje com poça e lixo |
| telhado | `ar_condicionado_teto` | - | 64×134 | (32, 102) | 2×2 | 104 | n | P1 | Ar-condicionado sobre a laje |
| sobreposicao | `letreiro_lanchonete` | x/y | 176×201 | (16, 113) | 10×1 | 118 | n | P1 | Letreiro de letras soltas sobre a platibanda (néon apagado, âmbar) |
| objeto | `passarela` | x/y | 64×114 | (48, 82) | 1×3 | 104 | n | P1 | Passarela do 2º andar com guarda-corpo (módulo) |
| objeto | `passarela_pilar` | x/y | 64×114 | (48, 82) | 1×3 | 104 | n | P1 | Passarela com pilar de apoio |
| objeto | `escada` | x/y | 145×108 | (33, 36) | 7×2 | 103 | s | P1 | Escada externa até a passarela (sobe para +L) |
| objeto | `carro_a` | x/y | 160×99 | (48, 19) | 7×3 | 37 | s | P1 | Sedã azul abandonado |
| objeto | `carro_b` | x/y | 160×110 | (48, 30) | 7×3 | 40 | s | P1 | Perua bege (a da lanterna) |
| objeto | `carro_c` | x/y | 160×107 | (48, 27) | 7×3 | 39 | s | P1 | Picape verde |
| objeto | `carro_d` | x/y | 160×99 | (48, 19) | 7×3 | 37 | s | P1 | Sedã cinza empoeirado |
| objeto | `carro_e` | x/y | 160×110 | (48, 30) | 7×3 | 40 | s | P1 | Perua marrom |
| objeto | `carro_f` | x/y | 160×107 | (48, 27) | 7×3 | 39 | s | P1 | Picape bege enlameada (deslizamento) |
| objeto | `deslizamento_a` | - | 64×40 | (32, 8) | 2×2 | 23 | s | P1 | Monte de terra e pedras |
| objeto | `deslizamento_b` | - | 64×42 | (32, 10) | 2×2 | 17 | s | P1 | Monte de terra com tronco |
| objeto | `deslizamento_grande` | - | 256×138 | (128, 10) | 8×8 | 64 | s | P1 | Monte grande de terra, pedras e troncos (bloqueia a estrada) |
| objeto | `maquina_refrigerante` | x/y | 48×76 | (16, 52) | 2×1 | 54 | s | P1 | Máquina de refrigerante |
| objeto | `freezer_gelo` | x/y | 48×52 | (16, 28) | 2×1 | 30 | s | P1 | Freezer de gelo |
| objeto | `mesa_piquenique` | x/y | 96×60 | (48, 12) | 3×3 | 20 | s | P1 | Mesa de piquenique |
| objeto | `cacamba` | x/y | 96×81 | (32, 33) | 4×2 | 34 | s | P1 | Caçamba de lixo |
| objeto | `lixeira` | - | 32×41 | (16, 25) | 1×1 | 28 | s | P1 | Lata de lixo de metal |
| objeto | `lixeira_tombada` | x/y | 48×29 | (16, 5) | 2×1 | 8 | n | P2 | Lata de lixo tombada |
| objeto | `caixa_papelao` | - | 32×24 | (16, 8) | 1×1 | 10 | n | P2 | Caixa de papelão |
| objeto | `pneu` | - | 32×17 | (16, 1) | 1×1 | 4 | n | P2 | Pneu velho |
| objeto | `poste` | - | 33×123 | (16, 107) | 1×1 | 114 | s | P1 | Poste com luz de sódio |
| objeto | `poste_madeira` | - | 42×188 | (21, 172) | 1×1 | 178 | s | P1 | Poste de madeira com transformador |
| sobreposicao | `fios` | x/y | 158×237 | (16, 165) | 8×1 | 166 | n | P1 | Fios entre dois postes de madeira (8 células) |
| objeto | `placa_curva` | x/y | 32×68 | (16, 52) | 1×1 | 56 | s | P2 | Placa de curva (amarela) |
| objeto | `placa_obras` | x/y | 32×68 | (16, 52) | 1×1 | 56 | s | P1 | Placa de obras (laranja) |
| objeto | `placa_velocidade` | x/y | 32×68 | (16, 52) | 1×1 | 56 | s | P2 | Placa de velocidade |
| objeto | `cone` | - | 32×30 | (16, 14) | 1×1 | 20 | n | P1 | Cone de trânsito |
| objeto | `cavalete` | x/y | 80×82 | (16, 42) | 4×1 | 47 | s | P1 | Cavalete ESTRADA FECHADA |
| objeto | `guard_rail` | x/y | 48×44 | (16, 20) | 2×1 | 22 | s | P1 | Guard-rail (módulo de 2 células) |
| objeto | `guard_rail_torto` | x/y | 48×44 | (16, 20) | 2×1 | 22 | s | P1 | Guard-rail torto/quebrado |
| sobreposicao | `placa_motel` | y | 80×148 | (16, 108) | 4×1 | 112 | s | P1 | Letreiro do motel (MOTEL / VAGAS, néon apagado) |
| sobreposicao | `placa_lanchonete` | x/y | 64×97 | (16, 65) | 3×1 | 68 | s | P2 | Placa da lanchonete em dois postes |
| objeto | `placa_trilha` | - | 32×40 | (16, 24) | 1×1 | 28 | s | P2 | Placa da trilha de serviço |
| objeto | `balcao` | x/y | 32×43 | (16, 27) | 1×1 | 28 | s | P1 | Balcão da lanchonete (módulo) |
| objeto | `banquinho` | - | 32×30 | (16, 14) | 1×1 | 18 | s | P1 | Banquinho giratório do balcão |
| objeto | `mesa` | - | 32×36 | (16, 20) | 1×1 | 21 | s | P1 | Mesa com prato pela metade e xícara |
| objeto | `caixa_registradora` | - | 32×51 | (16, 35) | 1×1 | 39 | n | P1 | Caixa registradora com gaveta aberta |
| objeto | `telefone` | - | 32×44 | (16, 28) | 1×1 | 33 | n | P1 | Telefone (mudo) sobre o balcão |
| objeto | `telefone_parede` | x/y | 32×61 | (16, 45) | 1×1 | 50 | n | P1 | Telefone de parede da lanchonete, fone pendurado pelo fio (vai na célula da parede, encostado nela; elevação 22) (T-060) |
| objeto | `radio` | - | 32×52 | (16, 36) | 1×1 | 45 | n | P1 | Rádio de balcão (sobre `balcao`) (T-060) |
| objeto | `prato` | - | 32×43 | (16, 27) | 1×1 | 29 | n | P1 | Prato com comida pela metade (sobre `balcao`) (T-060) |
| objeto | `bilhete` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Papel/bilhete no chão, genérico para documentos (T-060) |
| objeto | `bilhete_balcao` | - | 32×44 | (16, 28) | 1×1 | 28 | n | P1 | Papel/bilhete sobre o balcão (sobre `balcao`) (T-060) |
| objeto | `balcao_recepcao` | x/y | 32×45 | (16, 29) | 1×1 | 30 | s | P1 | Balcão da recepção do motel (módulo, madeira) (T-060) |
| objeto | `livro_hospedes` | - | 32×44 | (16, 28) | 1×1 | 32 | n | P1 | Livro de hóspedes aberto com caneta (sobre `balcao_recepcao`) (T-060) |
| objeto | `placa_trilha_ashford` | x/y | 96×91 | (16, 43) | 5×1 | 48 | s | P1 | Placa de madeira `TRILHA DE SERVIÇO` / `ASHFORD 9 KM` → (T-060) |
| objeto | `cama` | x/y | 80×66 | (32, 26) | 3×2 | 26 | s | P1 | Cama do motel (salvar) |
| objeto | `criado_mudo` | - | 32×32 | (16, 16) | 1×1 | 18 | s | P2 | Criado-mudo do quarto |
| objeto | `pinheiro_a` | - | 76×170 | (38, 154) | 1×1 | 150 | s | P1 | Pinheiro alto |
| objeto | `pinheiro_b` | - | 68×140 | (34, 124) | 1×1 | 120 | s | P1 | Pinheiro médio |
| objeto | `pinheiro_c` | - | 52×100 | (26, 84) | 1×1 | 80 | s | P2 | Pinheiro jovem |
| objeto | `arvore_a` | - | 108×124 | (54, 108) | 1×1 | 104 | s | P1 | Árvore de copa larga |
| objeto | `arvore_b` | - | 92×108 | (46, 92) | 1×1 | 88 | s | P2 | Árvore amarelando |
| objeto | `arbusto_a` | - | 50×51 | (25, 35) | 1×1 | 32 | s | P1 | Arbusto |
| objeto | `arbusto_b` | - | 38×37 | (19, 21) | 1×1 | 20 | s | P1 | Arbusto pequeno |
| objeto | `tufo_grama_a` | - | 32×29 | (16, 13) | 1×1 | 9 | n | P1 | Tufo de capim |
| objeto | `tufo_grama_b` | - | 32×32 | (16, 16) | 1×1 | 12 | n | P1 | Tufo de capim alto e seco |
| objeto | `tufo_grama_c` | - | 32×25 | (16, 9) | 1×1 | 6 | n | P2 | Mato na rachadura |
| objeto | `pedra_a` | - | 34×34 | (17, 18) | 1×1 | 10 | n | P1 | Pedra pequena |
| objeto | `pedra_b` | - | 66×66 | (33, 34) | 2×2 | 24 | s | P1 | Pedra grande |
| objeto | `pedra_c` | - | 64×60 | (32, 28) | 2×2 | 20 | s | P2 | Pedras amontoadas |
| objeto | `saco_lixo` | - | 40×40 | (20, 24) | 1×1 | 14 | n | P2 | Saco de lixo |
| objeto | `tronco` | x/y | 80×50 | (16, 10) | 4×1 | 12 | s | P1 | Tronco caído |
| objeto | `toco` | - | 32×23 | (16, 7) | 1×1 | 10 | s | P2 | Toco de árvore |

## 4. Como rodar

`python3 -I scripts/art/iso/gerar_cenario_iso.py [--saida <pasta>] [--paleta <pasta>] [--previa <pasta>] [--posto "NOME"] [--igreja "L1|L2"] [--placa-halden "L1|L2"] [--icones <pasta>]` (T-133: `--icones` grava o ícone da faca, padrão `assets/ui/itens/`)

- Determinístico (mesma entrada, mesma saída); ~9 s sem prévias, ~20 s com prévias.
- `--previa`: `interacao` (objetos de interação da T-060: lanchonete, recepção e placa da trilha), `parada_fachada` (motel de 2 andares + lanchonete + estacionamento + estrada, ×1 e ×2, recortes ×3), `parada_corte` (sem telhados, fachadas, passarela e escada: interiores), `deslizamento` (estrada bloqueada com carros, cones, cavalete e guard-rail), sempre com o protagonista para escala, e `folha_pecas_x2.png`.
- Os PNG de `assets/tiles/iso/` são sobrescritos ao rodar de novo; retoques do dono ficam em `art-source/iso/tiles/`.
- Sem modelos `.lua`: as peças saem prontas em PNG (decisão 35); para retocar, abrir o PNG no Aseprite com a paleta `.gpl`.
- Para mudar uma peça: funções `*_boxes` (caixas em px do mundo: L comprimento, A largura, z altura, com material por pixel), `asphalt`/`grass`/`dirt`/… (chão), `wall_*` (paredes), `pinheiro`/`arvore`/`arbusto`/`tufo`/`pedra` (2D) e `catalog()`.

## 5. Para a T-067 (mapa novo)

- Desenhar a camada `decoracao` junto do chão (não ordenar com os atores) e a `telhado` escondida quando o jogador estiver dentro do prédio (como as fachadas).
- `telhado_motel` tem 6 células de fundo (o motel do mapa v1 tem 5); `telhado_motel_fim` vai na última célula (+x). `fios_x` liga postes de madeira a cada 8 células, na mesma linha.
- Objetos maiores ocupam mais células: rever posições no mapa (carros 7×3, letreiro do motel 4×1, cavalete 4×1, caçamba 4×2, mesa de piquenique 3×3, deslizamento grande 8×8).

## 6. Objetos de interação e retrato (T-060)

- Caixa registradora aberta: já existia (`caixa_registradora`, gaveta aberta); não foi refeita. Telefone de balcão (`telefone`) e mesa com prato (`mesa`) continuam; o `prato` novo é para o balcão.
- Itens `sobre` um balcão usam `elevacao` = altura do tampo (`balcao` 28, `balcao_recepcao` 30). O brilho de interação é do jogo, não da arte.
- Retrato do protagonista para a UI: `assets/ui/retrato_protagonista.png` (64×64, fundo transparente, rosto e busto, expressão cansada; só cores do sprite iso). Gerador: `python3 -I scripts/art/gerar_retrato.py [--saida <png>] [--previa <pasta>]`.

## 7. Kit da floresta (T-070)

Roteiro 7.3 e decisão 41. Mesmo gerador, mesmo formato e convenções; peças novas têm `"tarefa": "T-070"` no manifesto. Nenhuma peça existente mudou (PNG e manifesto idênticos).

- **Paleta:** +1 cor, `sangue` `5a201b` (41 no total), usada só em uma mancha pequena junto do focinho do cervo. Trator em âmbar desbotado, lona em azul, galão em verde; sem vermelho.
- **Fonte:** novas letras `J P Q W X Y Z`, `- — . /` e acentos/cedilha desenhados (`text_on_pt`: `Á À Â Ã É Ê Í Ó Ô Õ Ú Ç`).
- **Placa da Halden:** texto em `TEXTO_PLACA_HALDEN` (linhas separadas por `|`), ou `--placa-halden "LINHA 1|LINHA 2"` (T-069). A largura de `cerca_placa` cresce com o texto (mín. 4 células; hoje 5).
- **Casa de manutenção:** paredes `parede_manutencao_ext_{lisa,porta,porta_cadeado,janela,janela_quebrada}`, `parede_manutencao_int_{lisa,porta,janela,ferramentas}` (x/y) e `canto_manutencao_ext`, 1 andar (76 px), mesma convenção das outras paredes. `porta_cadeado` é sólida; ao abrir, o jogo troca por `porta`. Telhado `telhado_manutencao(_b)` por célula, `elevacao` 76.
- **Bancada:** tampo em z 26; `pe_de_cabra_bancada` tem `elevacao` 26 e `sobre: bancada`.
- **Chão com orientação:** `_borda_n` = mata no lado de A pequeno (fundo da célula), `_borda_s` = lado de A grande; `chao_lama_pneu` é uma roda (repita a 3–4 células para o par); `decal_marcas_pneu` já traz o par.
- **Portões:** `portao_tela` (fechado, cadeado, sólido) e `portao_tela_aberto` (folha girada para +A, 3×3, não sólido); `portao_halden_aberto` (6×3, pilares nas duas pontas, folhas abertas para +A). Na estrada ao longo de x, use a versão `_y` atravessando a pista.
- **Trilha soterrada:** `chao_soterrado` + `soterramento` (6×6) + `soterramento_b` (4×4) + `arvore_caida`. T-080: montes altos (~2,6 m e ~1,6 m) com contorno, encostas claras/escuras, pé encharcado, pedras claras, toras com corte claro, raízes e pinheiros tombados por cima (`slide_mound`); `chao_soterrado` mais escuro que a trilha, para o monte se ler na neblina do dia.
- **Prévias** (`--previa`): `floresta_trilha` (mata, trilha, lama com marcas, madeireira, cervo, cerca com placa), `floresta_manutencao` e `floresta_manutencao_corte` (casa, bancada, pé de cabra, portões de tela), `floresta_estrada` (estrada de serviço, portões da Halden, trilha soterrada) e `folha_floresta_x2.png`, sempre com o protagonista. Interiores (T-078): ver seção 8.

| Camada | Peça | Or. | Tamanho | Âncora | Células | Altura | Sól. | Prior. | Descrição |
|---|---|---|---|---|---|---|---|---|---|
| parede | `parede_manutencao_ext_lisa` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Parede manutencao lisa, face frente (fachada) |
| parede | `parede_manutencao_ext_porta` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P1 | Parede manutencao porta, face frente (fachada) |
| parede | `parede_manutencao_ext_porta_cadeado` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Parede manutencao porta cadeado, face frente (fachada) |
| parede | `parede_manutencao_ext_janela` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Parede manutencao janela, face frente (fachada) |
| parede | `parede_manutencao_ext_janela_quebrada` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P2 | Parede manutencao janela quebrada, face frente (fachada) |
| parede | `canto_manutencao_ext` | - | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Pilar de canto externo (fecha frente + lateral) |
| parede | `parede_manutencao_int_lisa` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Parede manutencao lisa, face fundo (interior) |
| parede | `parede_manutencao_int_porta` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P1 | Parede manutencao porta, face fundo (interior) |
| parede | `parede_manutencao_int_janela` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Parede manutencao janela, face fundo (interior) |
| parede | `parede_manutencao_int_ferramentas` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Parede manutencao ferramentas, face fundo (interior) |
| chao | `chao_mata` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Chão da mata: terra escura com agulhas de pinheiro |
| chao | `chao_mata_b` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Chão da mata com musgo |
| chao | `chao_mata_c` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Chão da mata com folhas secas |
| chao | `chao_trilha` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Trilha de terra batida |
| chao | `chao_trilha_lama` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P2 | Trilha com lama |
| chao | `chao_trilha_raizes` | x/y | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Trilha com raízes atravessando (ao longo do eixo) |
| chao | `chao_trilha_borda_n` | x/y | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Borda da trilha: mata no lado de trás da célula (n) |
| chao | `chao_trilha_borda_s` | x/y | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Borda da trilha: mata no lado da frente da célula (s) |
| chao | `chao_lama_pneu` | x/y | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Lama com marca de pneu de máquina pesada ao longo do eixo (1 roda; a outra a 3-4 células) |
| chao | `chao_cascalho_sulco` | x/y | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Cascalho da estrada de serviço com sulco de roda |
| chao | `chao_cascalho_borda_n` | x/y | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Borda da estrada de serviço: mata no lado de trás (n) |
| chao | `chao_cascalho_borda_s` | x/y | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Borda da estrada de serviço: mata no lado da frente (s) |
| chao | `chao_madeira` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Piso de tábuas da casa de manutenção |
| chao | `chao_madeira_b` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P2 | Piso de tábuas sujo de barro |
| chao | `chao_soterrado` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Terra revirada e molhada do deslizamento (trilha soterrada) |
| decoracao | `decal_agulhas` | - | 96×48 | (48, 0) | 3×3 | 0 | n | P1 | Agulhas de pinheiro e pinhas |
| decoracao | `decal_folhas_mata` | - | 96×48 | (48, 0) | 3×3 | 0 | n | P1 | Folhas secas e gravetos (mata) |
| decoracao | `decal_raizes` | x/y | 80×40 | (32, 0) | 3×2 | 0 | n | P1 | Raízes expostas (a árvore fica do lado L = 0) |
| decoracao | `decal_terra_revirada` | - | 144×72 | (64, 0) | 5×4 | 0 | n | P1 | Terra revirada (em volta do cervo) |
| decoracao | `decal_serragem` | - | 80×40 | (32, 0) | 3×2 | 0 | n | P1 | Serragem e lascas (madeireira) |
| decoracao | `decal_marcas_pneu` | x/y | 160×80 | (64, 0) | 6×4 | 0 | n | P1 | Marcas de pneu de veículo pesado na lama (par de rodas) |
| objeto | `pinheiro_d` | - | 84×190 | (42, 174) | 1×1 | 170 | s | P1 | Pinheiro muito alto |
| objeto | `pinheiro_e` | - | 60×150 | (30, 134) | 1×1 | 130 | s | P1 | Pinheiro estreito e escuro |
| objeto | `pinheiro_seco` | - | 60×140 | (30, 124) | 1×1 | 120 | s | P2 | Pinheiro seco |
| objeto | `arbusto_c` | - | 60×62 | (30, 46) | 1×1 | 42 | s | P1 | Arbusto grande e denso |
| objeto | `arbusto_d` | - | 44×44 | (22, 28) | 1×1 | 26 | s | P1 | Arbusto escuro |
| objeto | `arbusto_seco` | - | 46×46 | (23, 30) | 1×1 | 28 | s | P2 | Arbusto seco |
| objeto | `sub_bosque_a` | - | 76×58 | (38, 26) | 2×2 | 22 | s | P1 | Sub-bosque: moita baixa com capim e samambaias (2 x 2) |
| objeto | `sub_bosque_b` | - | 76×58 | (38, 26) | 2×2 | 20 | s | P2 | Sub-bosque mais seco (2 x 2) |
| objeto | `samambaia_a` | - | 36×34 | (18, 18) | 1×1 | 16 | n | P1 | Samambaia |
| objeto | `samambaia_b` | - | 32×29 | (16, 13) | 1×1 | 11 | n | P1 | Samambaia pequena amarelando |
| objeto | `arvore_caida` | x/y | 144×96 | (32, 24) | 7×2 | 30 | s | P1 | Pinheiro caído com raiz e terra (raiz em L = 0) |
| objeto | `toco_serrado` | - | 32×20 | (16, 4) | 1×1 | 8 | s | P1 | Toco cortado a motosserra |
| objeto | `pilha_toras` | x/y | 144×91 | (48, 19) | 6×3 | 30 | s | P1 | Pilha de toras da madeireira |
| objeto | `maquina_florestal` | x/y | 192×144 | (64, 48) | 8×4 | 77 | s | P1 | Trator florestal (arrastador) abandonado e enferrujado, frente em +L |
| objeto | `motosserra` | x/y | 48×29 | (16, 5) | 2×1 | 10 | n | P1 | Motosserra largada no chão |
| objeto | `galao` | - | 32×28 | (16, 12) | 1×1 | 17 | n | P1 | Galão de combustível |
| objeto | `galao_tombado` | x/y | 32×23 | (16, 7) | 1×1 | 10 | n | P2 | Galão tombado vazando |
| objeto | `lona` | x/y | 80×40 | (32, 0) | 3×2 | 11 | s | P1 | Lona azul jogada sobre material |
| objeto | `cervo_morto` | x/y | 80×40 | (32, 0) | 3×2 | 11 | n | P1 | Cervo morto, corpo intacto (pouco sangue no focinho) |
| objeto | `cerca_arame` | x/y | 48×63 | (16, 39) | 2×1 | 42 | s | P1 | Cerca de arame farpado (módulo de 2 células, mourão no início) |
| objeto | `cerca_arame_caida` | x/y | 48×63 | (16, 39) | 2×1 | 42 | s | P2 | Cerca com os fios caídos |
| objeto | `cerca_arame_fim` | - | 32×55 | (16, 39) | 1×1 | 42 | s | P1 | Mourão que fecha a cerca |
| objeto | `cerca_placa` | x/y | 96×87 | (16, 39) | 5×1 | 42 | s | P1 | Cerca com placa PROPRIEDADE HALDEN / ÁREA DE CAPTAÇÃO (5 células; texto em TEXTO_PLACA_HALDEN) |
| objeto | `portao_tela` | x/y | 64×93 | (16, 61) | 3×1 | 65 | s | P1 | Portão de tela fechado com corrente e cadeado |
| objeto | `portao_tela_aberto` | x/y | 96×107 | (48, 59) | 3×3 | 62 | n | P1 | Portão de tela aberto (folha girada para +A, cadeado aberto) |
| objeto | `portao_halden_aberto` | x/y | 144×130 | (48, 58) | 6×3 | 60 | n | P1 | Portão da Halden aberto na estrada de serviço (pilares em L 0 e L 96; folhas para +A) |
| telhado | `telhado_manutencao` | - | 32×95 | (16, 79) | 1×1 | 79 | n | P1 | Telhado de zinco da casa de manutenção |
| telhado | `telhado_manutencao_b` | - | 32×95 | (16, 79) | 1×1 | 79 | n | P2 | Telhado de zinco furado e enferrujado |
| objeto | `bancada` | x/y | 64×60 | (16, 28) | 3×1 | 32 | s | P1 | Bancada com morsa e ferramentas (encostar na parede) |
| objeto | `pe_de_cabra` | x/y | 48×24 | (16, 0) | 2×1 | 5 | n | P1 | Pé de cabra no chão |
| objeto | `pe_de_cabra_bancada` | x/y | 48×45 | (16, 21) | 2×1 | 31 | n | P1 | Pé de cabra sobre a bancada |
| objeto | `soterramento` | - | 192×147 | (96, 51) | 6×6 | 71 | s | P1 | Trilha soterrada: monte de terra molhada, pedras, toras e pinheiros tombados (6 x 6) |
| objeto | `soterramento_b` | - | 128×88 | (64, 24) | 4×4 | 44 | s | P1 | Terra do deslizamento na borda da trilha: monte menor com pedras, tora e pinheiro tombado (4 x 4) |

## 8. Kit de interiores (T-078)

Decisão 44: interiores são mapas próprios, com muito mais detalhe. Mesmo gerador, formato e escala (tile 32×16); peças novas têm `"tarefa": "T-078"` no manifesto. Nenhuma peça existente mudou (PNG e manifesto idênticos). **Paleta sem cores novas** (41); sem vermelho: o extintor é laranja apagado. Textos em pt-BR: `CARDÁPIO` (CAFÉ, TORTA, OVOS), `GELO`, `WC`, números dos quartos.

- **Paredes cheias (fundo):** mesma família e altura das `_int` (lanchonete 84, motel e manutenção 76), na borda de trás da célula. Tipos novos: `porta_aberta` (vão real + folha girada para dentro, +A), `janela_noite` / `janela_dia` (luz de fora: chuva e pinheiros à noite; céu nublado de dia), `porta_banheiro` (placa WC), `porta_quarto_1`…`_8` (motel, `QUARTOS_MOTEL`), e acabamento `azulejo` (cozinha e banheiros; lanchonete branco/azul, motel creme/verde) com `azulejo_porta`, `azulejo_porta_aberta` etc. A `porta` fechada continua a das `_int`. Portas não são sólidas.
- **Paredes cortadas:** `parede_{predio}_corte_{rodape|meia}` (8 / 24 px), `_porta` (vão com soleira) e `canto_{predio}_corte_*`; tampa escura = corte. Servem para a frente do mapa e para divisórias. Sugestão para a T-077: a divisória fica **cheia** quando o jogador está no cômodo da frente e vira **corte** quando ele entra no de trás (prévias `int_*` × `int_*_corte`).
- **Encostar na parede:** objetos com fundo em A 0 (estantes, geladeira, camas, cômoda…) só nas paredes de trás (x na borda de cima, y na borda esquerda). Itens de parede (`menu_parede`, `espelho`, `quadro_chaves`, `luminaria_parede`, `extintor`, `cortina`, `quadro`, `toalha`, `quadro_ferramentas`) vão na **célula da parede**, com `elevacao`; a `cortina` vai na célula da janela do motel.
- **Bagunça de fuga:** `cama_casal_desfeita`, `cama_solteiro_desfeita`, `comoda_aberta`, `mala_aberta`, `decal_roupas`, `decal_lencol`, `cadeira_tombada`.
- **Prévias** (`--previa`): `int_lanchonete` / `int_lanchonete_corte`, `int_motel` / `int_motel_corte`, `int_manutencao` e `folha_interiores_x2.png`, com o protagonista.

| Camada | Peça | Or. | Tamanho | Âncora | Células | Altura | Sól. | Prior. | Descrição |
|---|---|---|---|---|---|---|---|---|---|
| parede | `parede_lanchonete_int_porta_aberta` | x/y | 32×100 | (16, 84) | 1×1 | 84 | n | P1 | Parede lanchonete cheia (fundo do interior): porta aberta (folha girada para dentro, +A) |
| parede | `parede_lanchonete_int_porta_banheiro` | x/y | 32×100 | (16, 84) | 1×1 | 84 | n | P1 | Parede lanchonete cheia (fundo do interior): porta do banheiro (placa WC) |
| parede | `parede_lanchonete_int_janela_noite` | x/y | 32×100 | (16, 84) | 1×1 | 84 | s | P1 | Parede lanchonete cheia (fundo do interior): janela com luz de fora à noite (chuva) |
| parede | `parede_lanchonete_int_janela_dia` | x/y | 32×100 | (16, 84) | 1×1 | 84 | s | P1 | Parede lanchonete cheia (fundo do interior): janela com luz de fora de dia (nublado) |
| parede | `parede_lanchonete_int_azulejo` | x/y | 32×100 | (16, 84) | 1×1 | 84 | s | P1 | Parede lanchonete cheia (fundo do interior), azulejo: lisa |
| parede | `parede_lanchonete_int_azulejo_porta` | x/y | 32×100 | (16, 84) | 1×1 | 84 | n | P1 | Parede lanchonete cheia (fundo do interior), azulejo: porta fechada |
| parede | `parede_lanchonete_int_azulejo_porta_aberta` | x/y | 32×100 | (16, 84) | 1×1 | 84 | n | P1 | Parede lanchonete cheia (fundo do interior), azulejo: porta aberta (folha girada para dentro, +A) |
| parede | `parede_lanchonete_int_azulejo_porta_banheiro` | x/y | 32×100 | (16, 84) | 1×1 | 84 | n | P1 | Parede lanchonete cheia (fundo do interior), azulejo: porta do banheiro (placa WC) |
| parede | `parede_lanchonete_int_azulejo_janela_noite` | x/y | 32×100 | (16, 84) | 1×1 | 84 | s | P1 | Parede lanchonete cheia (fundo do interior), azulejo: janela com luz de fora à noite (chuva) |
| parede | `parede_lanchonete_int_azulejo_janela_dia` | x/y | 32×100 | (16, 84) | 1×1 | 84 | s | P1 | Parede lanchonete cheia (fundo do interior), azulejo: janela com luz de fora de dia (nublado) |
| parede | `parede_motel_int_porta_aberta` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P1 | Parede motel cheia (fundo do interior): porta aberta (folha girada para dentro, +A) |
| parede | `parede_motel_int_janela_noite` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Parede motel cheia (fundo do interior): janela com luz de fora à noite (chuva) |
| parede | `parede_motel_int_janela_dia` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Parede motel cheia (fundo do interior): janela com luz de fora de dia (nublado) |
| parede | `parede_motel_int_porta_quarto_1` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P1 | Parede motel cheia (fundo do interior): porta do quarto 1 (número na placa) |
| parede | `parede_motel_int_porta_quarto_2` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P1 | Parede motel cheia (fundo do interior): porta do quarto 2 (número na placa) |
| parede | `parede_motel_int_porta_quarto_3` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P1 | Parede motel cheia (fundo do interior): porta do quarto 3 (número na placa) |
| parede | `parede_motel_int_porta_quarto_4` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P1 | Parede motel cheia (fundo do interior): porta do quarto 4 (número na placa) |
| parede | `parede_motel_int_porta_quarto_5` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P1 | Parede motel cheia (fundo do interior): porta do quarto 5 (número na placa) |
| parede | `parede_motel_int_porta_quarto_6` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P1 | Parede motel cheia (fundo do interior): porta do quarto 6 (número na placa) |
| parede | `parede_motel_int_porta_quarto_7` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P1 | Parede motel cheia (fundo do interior): porta do quarto 7 (número na placa) |
| parede | `parede_motel_int_porta_quarto_8` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P1 | Parede motel cheia (fundo do interior): porta do quarto 8 (número na placa) |
| parede | `parede_motel_int_azulejo` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Parede motel cheia (fundo do interior), azulejo: lisa |
| parede | `parede_motel_int_azulejo_porta` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P1 | Parede motel cheia (fundo do interior), azulejo: porta fechada |
| parede | `parede_motel_int_azulejo_porta_aberta` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P1 | Parede motel cheia (fundo do interior), azulejo: porta aberta (folha girada para dentro, +A) |
| parede | `parede_manutencao_int_porta_aberta` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P1 | Parede manutenção cheia (fundo do interior): porta aberta (folha girada para dentro, +A) |
| parede | `parede_manutencao_int_janela_noite` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Parede manutenção cheia (fundo do interior): janela com luz de fora à noite (chuva) |
| parede | `parede_manutencao_int_janela_dia` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Parede manutenção cheia (fundo do interior): janela com luz de fora de dia (nublado) |
| parede | `parede_lanchonete_corte_rodape` | x/y | 32×24 | (16, 8) | 1×1 | 8 | s | P1 | Parede lanchonete cortada (só o rodapé, 8 px): frente do mapa interno ou divisória |
| parede | `parede_lanchonete_corte_rodape_porta` | x/y | 32×24 | (16, 8) | 1×1 | 8 | n | P1 | Parede lanchonete cortada (só o rodapé) com vão de porta e soleira |
| parede | `canto_lanchonete_corte_rodape` | - | 32×24 | (16, 8) | 1×1 | 8 | s | P1 | Pilar que fecha o encontro de duas paredes cortadas (só o rodapé) |
| parede | `parede_lanchonete_corte_meia` | x/y | 32×40 | (16, 24) | 1×1 | 24 | s | P1 | Parede lanchonete cortada (meia altura, 24 px): frente do mapa interno ou divisória |
| parede | `parede_lanchonete_corte_meia_porta` | x/y | 32×40 | (16, 24) | 1×1 | 24 | n | P1 | Parede lanchonete cortada (meia altura) com vão de porta e soleira |
| parede | `canto_lanchonete_corte_meia` | - | 32×40 | (16, 24) | 1×1 | 24 | s | P1 | Pilar que fecha o encontro de duas paredes cortadas (meia altura) |
| parede | `parede_motel_corte_rodape` | x/y | 32×24 | (16, 8) | 1×1 | 8 | s | P1 | Parede motel cortada (só o rodapé, 8 px): frente do mapa interno ou divisória |
| parede | `parede_motel_corte_rodape_porta` | x/y | 32×24 | (16, 8) | 1×1 | 8 | n | P1 | Parede motel cortada (só o rodapé) com vão de porta e soleira |
| parede | `canto_motel_corte_rodape` | - | 32×24 | (16, 8) | 1×1 | 8 | s | P1 | Pilar que fecha o encontro de duas paredes cortadas (só o rodapé) |
| parede | `parede_motel_corte_meia` | x/y | 32×40 | (16, 24) | 1×1 | 24 | s | P1 | Parede motel cortada (meia altura, 24 px): frente do mapa interno ou divisória |
| parede | `parede_motel_corte_meia_porta` | x/y | 32×40 | (16, 24) | 1×1 | 24 | n | P1 | Parede motel cortada (meia altura) com vão de porta e soleira |
| parede | `canto_motel_corte_meia` | - | 32×40 | (16, 24) | 1×1 | 24 | s | P1 | Pilar que fecha o encontro de duas paredes cortadas (meia altura) |
| parede | `parede_manutencao_corte_rodape` | x/y | 32×24 | (16, 8) | 1×1 | 8 | s | P1 | Parede manutenção cortada (só o rodapé, 8 px): frente do mapa interno ou divisória |
| parede | `parede_manutencao_corte_rodape_porta` | x/y | 32×24 | (16, 8) | 1×1 | 8 | n | P1 | Parede manutenção cortada (só o rodapé) com vão de porta e soleira |
| parede | `canto_manutencao_corte_rodape` | - | 32×24 | (16, 8) | 1×1 | 8 | s | P1 | Pilar que fecha o encontro de duas paredes cortadas (só o rodapé) |
| parede | `parede_manutencao_corte_meia` | x/y | 32×40 | (16, 24) | 1×1 | 24 | s | P1 | Parede manutenção cortada (meia altura, 24 px): frente do mapa interno ou divisória |
| parede | `parede_manutencao_corte_meia_porta` | x/y | 32×40 | (16, 24) | 1×1 | 24 | n | P1 | Parede manutenção cortada (meia altura) com vão de porta e soleira |
| parede | `canto_manutencao_corte_meia` | - | 32×40 | (16, 24) | 1×1 | 24 | s | P1 | Pilar que fecha o encontro de duas paredes cortadas (meia altura) |
| chao | `chao_lanchonete_b` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Piso xadrez gasto e sujo de barro |
| chao | `chao_cozinha` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Piso de lajota cerâmica da cozinha, com gordura |
| chao | `chao_cozinha_ralo` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P2 | Piso da cozinha com ralo |
| chao | `chao_banheiro` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Piso de pastilhas do banheiro da lanchonete |
| chao | `chao_concreto` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Concreto liso (depósito, casa de manutenção) |
| chao | `chao_concreto_b` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Concreto com mancha de óleo |
| chao | `chao_motel_carpete_b` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Carpete do quarto manchado |
| chao | `chao_motel_corredor` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Carpete do corredor do motel (losangos âmbar) |
| chao | `chao_motel_recepcao` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Tacos de madeira da recepção do motel |
| chao | `chao_motel_banheiro` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Ladrilho do banheiro do motel |
| decoracao | `decal_sujeira` | - | 96×48 | (48, 0) | 3×3 | 0 | n | P1 | Barro e pegadas no piso |
| decoracao | `decal_manchas` | - | 64×32 | (32, 0) | 2×2 | 0 | n | P1 | Manchas de café e água, anéis de copo |
| decoracao | `decal_papeis` | - | 64×32 | (32, 0) | 2×2 | 0 | n | P1 | Papéis espalhados no chão |
| decoracao | `decal_cacos` | - | 64×32 | (32, 0) | 2×2 | 0 | n | P1 | Cacos de vidro |
| decoracao | `decal_roupas` | - | 64×32 | (32, 0) | 2×2 | 0 | n | P1 | Roupas jogadas no chão (fuga às pressas) |
| decoracao | `decal_lencol` | - | 64×32 | (32, 0) | 2×2 | 0 | n | P1 | Lençol caído e amassado no chão |
| objeto | `cabine` | x/y | 80×70 | (32, 30) | 3×2 | 32 | s | P1 | Cabine estofada (âmbar) com mesa; fundo encostado na parede (A 0) |
| objeto | `cabine_rasgada` | x/y | 80×70 | (32, 30) | 3×2 | 32 | s | P2 | Cabine com o estofado rasgado |
| objeto | `mesa_cadeiras` | x/y | 64×52 | (32, 20) | 2×2 | 26 | s | P1 | Mesa da lanchonete com duas cadeiras, prato e xícara |
| objeto | `cadeira_lanchonete` | - | 32×38 | (16, 22) | 1×1 | 26 | s | P1 | Cadeira cromada com assento de vinil âmbar |
| objeto | `cadeira_tombada` | x/y | 48×24 | (16, 0) | 2×1 | 9 | n | P2 | Cadeira da lanchonete caída |
| objeto | `balcao_ponta` | x/y | 32×43 | (16, 27) | 1×1 | 28 | s | P1 | Ponta do balcão (fecha o módulo em +L) |
| objeto | `vitrine_tortas` | - | 32×53 | (16, 37) | 1×1 | 41 | n | P1 | Vitrine de tortas (cúpula) sobre o balcão (elevação 28, sobre `balcao`) |
| objeto | `maquina_cafe` | - | 32×57 | (16, 41) | 1×1 | 44 | n | P1 | Máquina de café com jarras, sobre o balcão (elevação 28, sobre `balcao`) |
| objeto | `jukebox` | - | 32×53 | (16, 37) | 1×1 | 42 | s | P1 | Jukebox apagada (encostar na parede) |
| objeto | `menu_parede` | x/y | 64×100 | (16, 68) | 3×1 | 71 | n | P1 | Quadro CARDÁPIO na parede (vai nas células da parede) (elevação 34, na célula da parede) |
| objeto | `bancada_inox` | x/y | 32×38 | (16, 22) | 1×1 | 24 | s | P1 | Bancada de inox da cozinha (módulo, encostar na parede) |
| objeto | `pia_cozinha` | x/y | 48×47 | (16, 23) | 2×1 | 33 | s | P1 | Pia de 2 cubas com pratos sujos |
| objeto | `fogao` | x/y | 32×46 | (16, 30) | 1×1 | 32 | s | P1 | Fogão industrial de 4 bocas com panela |
| objeto | `chapa` | x/y | 48×52 | (16, 28) | 2×1 | 30 | s | P1 | Chapa de lanches com espátula |
| objeto | `fritadeira` | x/y | 32×48 | (16, 32) | 1×1 | 34 | s | P1 | Fritadeira de 2 cubas |
| objeto | `geladeira` | x/y | 48×78 | (16, 54) | 2×1 | 56 | s | P1 | Geladeira comercial de inox (2 portas) |
| objeto | `prateleira_cozinha` | x/y | 48×76 | (16, 52) | 2×1 | 54 | s | P1 | Estante de aço com panelas, latas e pratos |
| objeto | `pratos_sujos` | - | 32×40 | (16, 24) | 1×1 | 29 | n | P1 | Pratos sujos e xícara caída (sobre a bancada de inox) (elevação 24, sobre `bancada_inox`) |
| objeto | `vaso` | x/y | 32×36 | (16, 20) | 1×1 | 23 | s | P1 | Vaso sanitário (caixa encostada na parede) |
| objeto | `pia_banheiro` | x/y | 32×37 | (16, 21) | 1×1 | 26 | s | P1 | Pia de coluna do banheiro |
| objeto | `espelho` | x/y | 32×63 | (16, 47) | 1×1 | 50 | n | P1 | Espelho de parede (sobre a pia) (elevação 30, na célula da parede) |
| objeto | `espelho_quebrado` | x/y | 32×63 | (16, 47) | 1×1 | 50 | n | P2 | Espelho trincado (elevação 30, na célula da parede) |
| objeto | `caixas_pilha` | - | 32×40 | (16, 24) | 1×1 | 28 | s | P1 | Pilha de caixas de papelão |
| objeto | `sacos` | - | 32×25 | (16, 9) | 1×1 | 12 | s | P1 | Sacos de farinha e batata (um furado) |
| objeto | `vassoura` | x/y | 32×53 | (16, 37) | 1×1 | 43 | n | P1 | Vassoura encostada na parede |
| objeto | `esfregao_balde` | - | 32×49 | (16, 33) | 1×1 | 40 | n | P1 | Balde com esfregão |
| objeto | `freezer_deposito` | x/y | 48×46 | (16, 22) | 2×1 | 24 | s | P1 | Freezer horizontal do depósito |
| objeto | `quadro_chaves` | x/y | 32×63 | (16, 47) | 1×1 | 50 | n | P1 | Quadro de chaves da recepção (faltam 2 chaves) (elevação 30, na célula da parede) |
| objeto | `campainha` | - | 32×43 | (16, 27) | 1×1 | 34 | n | P1 | Campainha de balcão (elevação 30, sobre `balcao_recepcao`) |
| objeto | `poltrona` | x/y | 32×40 | (16, 24) | 1×1 | 27 | s | P1 | Poltrona de espera, estofado gasto |
| objeto | `vaso_planta` | - | 32×37 | (16, 21) | 1×1 | 28 | s | P1 | Vaso com planta murcha |
| objeto | `folhetos` | - | 32×51 | (16, 35) | 1×1 | 39 | n | P2 | Expositor de folhetos sobre o balcão da recepção (elevação 30, sobre `balcao_recepcao`) |
| objeto | `luminaria_parede` | x/y | 32×64 | (16, 48) | 1×1 | 53 | n | P1 | Arandela do corredor (apagada) (elevação 44, na célula da parede) |
| objeto | `extintor` | x/y | 32×56 | (16, 40) | 1×1 | 44 | n | P1 | Extintor no suporte, com placa (laranja apagado) (elevação 10, na célula da parede) |
| objeto | `maquina_gelo` | x/y | 48×74 | (16, 50) | 2×1 | 52 | s | P1 | Máquina de gelo do corredor (GELO) |
| objeto | `cama_casal` | x/y | 96×76 | (48, 28) | 3×3 | 28 | s | P1 | Cama de casal arrumada |
| objeto | `cama_casal_desfeita` | x/y | 96×76 | (48, 28) | 3×3 | 28 | s | P1 | Cama de casal desfeita (lençol amassado, colcha embolada) |
| objeto | `cama_solteiro` | x/y | 80×66 | (32, 26) | 3×2 | 26 | s | P1 | Cama de solteiro |
| objeto | `cama_solteiro_desfeita` | x/y | 80×66 | (32, 26) | 3×2 | 26 | s | P2 | Cama de solteiro desfeita |
| objeto | `criado_mudo_abajur` | x/y | 32×42 | (16, 26) | 1×1 | 32 | s | P1 | Criado-mudo com abajur apagado |
| objeto | `comoda` | x/y | 48×52 | (16, 28) | 2×1 | 30 | s | P1 | Cômoda de gavetas |
| objeto | `comoda_aberta` | x/y | 48×52 | (16, 28) | 2×1 | 30 | s | P1 | Cômoda com gavetas abertas e roupas penduradas |
| objeto | `tv_tubo` | x/y | 32×66 | (16, 50) | 1×1 | 55 | n | P1 | TV de tubo com antena (sobre a cômoda) (elevação 30, sobre `comoda`) |
| objeto | `cadeira` | - | 32×40 | (16, 24) | 1×1 | 28 | s | P1 | Cadeira de madeira (quarto, casa de manutenção) |
| objeto | `cortina` | x/y | 32×79 | (16, 63) | 1×1 | 65 | n | P1 | Cortinas abertas na janela (mesma célula da janela do motel) (elevação 18, na célula da parede) |
| objeto | `quadro` | x/y | 32×61 | (16, 45) | 1×1 | 48 | n | P2 | Quadro de paisagem torto na parede (elevação 33, na célula da parede) |
| objeto | `mala` | - | 32×30 | (16, 14) | 1×1 | 20 | s | P1 | Mala fechada em pé |
| objeto | `mala_aberta` | x/y | 48×28 | (16, 4) | 2×1 | 7 | n | P1 | Mala aberta com roupas para fora (fuga) |
| objeto | `box_chuveiro` | x/y | 64×78 | (32, 46) | 2×2 | 61 | s | P1 | Box do chuveiro com cortina meio aberta |
| objeto | `toalha` | x/y | 32×58 | (16, 42) | 1×1 | 45 | n | P1 | Toalheiro com toalha (elevação 26, na célula da parede) |
| objeto | `prateleira_latas` | x/y | 48×74 | (16, 50) | 2×1 | 55 | s | P1 | Prateleira de madeira com latas, galões e ferramentas |
| objeto | `quadro_ferramentas` | x/y | 48×74 | (16, 50) | 2×1 | 52 | n | P1 | Painel de ferramentas com contornos (falta uma) (elevação 20, na célula da parede) |
| objeto | `gerador` | x/y | 48×45 | (16, 21) | 2×1 | 26 | s | P1 | Gerador a gasolina |
| objeto | `tambor` | - | 32×39 | (16, 23) | 1×1 | 26 | s | P1 | Tambor de 200 L azul |
| objeto | `tambor_b` | - | 32×39 | (16, 23) | 1×1 | 26 | s | P2 | Tambor de 200 L verde |
| objeto | `tambor_tombado` | x/y | 48×34 | (16, 10) | 2×1 | 13 | s | P1 | Tambor deitado vazando |
| objeto | `armario_metal` | x/y | 48×78 | (16, 54) | 2×1 | 56 | s | P1 | Armário de metal verde de 2 portas |
| objeto | `mesa_mapa` | x/y | 64×50 | (32, 18) | 2×2 | 25 | s | P1 | Mesa com mapa da região, caneca e lápis |
| objeto | `lampiao` | - | 32×26 | (16, 10) | 1×1 | 16 | n | P1 | Lampião a querosene (apagado) |
| objeto | `lampiao_mesa` | - | 32×46 | (16, 30) | 1×1 | 36 | n | P1 | Lampião sobre a mesa do mapa (elevação 20, sobre `mesa_mapa`) |
| objeto | `beliche` | x/y | 80×94 | (32, 54) | 3×2 | 56 | s | P1 | Beliche simples com escada |

## 9. Posto e entrada de Ashford (T-084)

Roteiro 7.4 e decisões 44, 45 e 50. Mesmo gerador, formato e escala; peças novas têm `"tarefa": "T-084"` no manifesto. Nenhuma peça existente mudou (PNG e manifesto idênticos). **Paleta sem cores novas** (41); o vermelho continua só no `sangue` (rastro na loja, decisão 45): hidrante e bandeira do correio em âmbar, cavalete da polícia azul e branco, placa de saída verde. Textos em pt-BR: `BEM-VINDO A / ASHFORD / DIRIJA COM CUIDADO` (`TEXTO_BEM_VINDO`), `POLÍCIA`, `SERRA NORTE` (Posto Serra Norte, glossário do AG06; sem marca real; `TEXTO_POSTO` ou `--posto "NOME"`), preços em `PRECOS` (GASOLINA, ETANOL, DIESEL; um dígito queimado), `CONVENIÊNCIA`, `24H`, `GELO`, `AR`, `BEBIDAS`, `TABACARIA`. Fonte: + vírgula.

- **Rua:** carros novos com portas abertas (folha girada 90° para +A; ocupam 7×5 células) e malas no teto ou na caçamba (`carro_g/h/i`), `carro_posto` (tampa do tanque aberta). Malas e roupas no chão: `mala_tombada(_b)`, `bolsa_viagem` + as da T-078 (`mala`, `mala_aberta`, `decal_roupas`). Gramado: `chao_gramado` (aparado) e `_b` (alto).
- **Posto:** `cobertura_posto` é um módulo de telhado por célula (camada `telhado`, elevação 100; forro a ~3,7 m) — usar `cobertura_posto_luz_x` na borda da frente (+y) e `_luz_y` na borda da direita (+x); `pilar_cobertura` sob ela. `ilha_bombas` (5×2) recebe `bomba`/`bomba_mangueira` (1×2, `sobre: ilha_bombas`, elevação 5) nas células do meio; `mangueira_chao` começa na célula logo à frente (+A) da `bomba_mangueira`, com `decal_combustivel`. Loja: paredes `parede_loja_ext_*` (92 px, 1 andar com platibanda), `canto_loja_ext`, `telhado_loja(_b)` e `letreiro_loja` (8 células, mesmas células da fachada).
- **Interiores (mapas próprios):** família `loja` como as da T-078: `parede_loja_int_*` (80 px; novas `porta_fundos`, `janela_interna` para a sala do gerente, `vitrine_dia/noite` e `porta_vidro` vistas de dentro, `cartazes`), azulejo e `parede_loja_corte_*`/`canto_loja_corte_*`. Itens sobre o balcão (`caixa_loja`, `expositor_balas`) usam elevação 28; `radio_comunicacao` vai sobre `mesa_escritorio` (elevação 26); `quadro_avisos` vai na célula da parede (elevação 30). A gaveta do `caixa_loja` está aberta com só um curativo (decisão 50).
- **Saque:** `gondola_saqueada`, `gondola_tombada`, `geladeira_bebidas_aberta`, `prateleira_cigarros` com maços faltando, `decal_mercadoria(_b)`, `cesta_compras`, `decal_sangue` (rastro até o homem ferido).
- **Prévias** (`--previa`): `entrada_ashford`, `posto`, `posto_sem_cobertura`, `int_posto` / `int_posto_corte` (com o homem ferido sentado) e `folha_posto_x2.png`, sempre com o protagonista.
- **Homem ferido** (sprite, não é peça): `assets/sprites/iso/homem_ferido_iso_48x48.png/.json`, gerado por `gerar_iso.py --personagem ferido` (ver `scripts/art/iso/LEIA-ME.md`).

| Camada | Peça | Or. | Tamanho | Âncora | Células | Altura | Sól. | Prior. | Descrição |
|---|---|---|---|---|---|---|---|---|---|
| chao | `chao_posto` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Pátio de concreto do posto (placas de 1 célula) |
| chao | `chao_posto_b` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Pátio do posto com mancha de óleo |
| chao | `chao_posto_c` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P2 | Pátio do posto com marcas de pneu |
| chao | `chao_gramado` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Gramado de casa aparado (faixas) |
| chao | `chao_gramado_b` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Gramado alto, sem cortar, com capim seco |
| chao | `chao_asfalto_bueiro` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P2 | Asfalto com tampa de bueiro |
| chao | `chao_loja` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Piso vinílico da loja de conveniência |
| chao | `chao_loja_b` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Piso da loja sujo de barro |
| chao | `chao_escritorio` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Carpete em placas da sala do gerente |
| decoracao | `decal_mercadoria` | - | 96×48 | (48, 0) | 3×3 | 0 | n | P1 | Mercadoria espalhada no chão (saque) |
| decoracao | `decal_mercadoria_b` | - | 64×32 | (32, 0) | 2×2 | 0 | n | P1 | Mercadoria espalhada (pouca) |
| decoracao | `decal_sangue` | - | 96×48 | (48, 0) | 3×3 | 0 | n | P1 | Rastro de gotas de sangue e mancha de mão (cor sangue, decisão 45) |
| decoracao | `decal_combustivel` | - | 96×48 | (48, 0) | 3×3 | 0 | n | P1 | Poça de combustível com reflexo |
| objeto | `carro_g` | x/y | 192×116 | (80, 20) | 7×5 | 46 | s | P1 | Sedã cinza com a porta aberta e malas no teto (porta ocupa até A 70) |
| objeto | `carro_h` | x/y | 192×130 | (80, 34) | 7×5 | 50 | s | P1 | Perua azul com as duas portas abertas e malas amarradas no bagageiro (porta ocupa até A 70) |
| objeto | `carro_i` | x/y | 192×123 | (80, 27) | 7×5 | 39 | s | P1 | Picape marrom com a porta aberta e malas na caçamba (porta ocupa até A 70) |
| objeto | `carro_posto` | x/y | 192×115 | (80, 19) | 7×5 | 37 | s | P1 | Sedã bege parado na bomba: porta aberta e tampa do tanque aberta (porta ocupa até A 70) |
| objeto | `barreira_concreto` | x/y | 80×62 | (16, 22) | 4×1 | 24 | s | P1 | Barreira de concreto (New Jersey) com faixa refletiva |
| objeto | `barreira_concreto_tombada` | x/y | 96×61 | (32, 13) | 4×2 | 13 | s | P1 | Barreira de concreto tombada de lado |
| objeto | `barreira_plastico` | x/y | 48×50 | (16, 26) | 2×1 | 30 | s | P1 | Barreira plástica laranja e branca |
| objeto | `barreira_plastico_tombada` | x/y | 64×42 | (32, 10) | 2×2 | 11 | n | P1 | Barreira plástica tombada |
| objeto | `cavalete_policia` | x/y | 80×78 | (16, 38) | 4×1 | 42 | s | P1 | Cavalete da polícia (POLÍCIA) |
| objeto | `cavalete_policia_tombado` | x/y | 112×58 | (48, 2) | 4×3 | 4 | n | P1 | Cavalete da polícia caído no chão |
| objeto | `placa_bem_vindo` | x/y | 112×134 | (16, 78) | 6×1 | 80 | s | P1 | Placa BEM-VINDO A / ASHFORD em postes de madeira (texto em TEXTO_BEM_VINDO) |
| objeto | `poste_rua` | x/y | 64×154 | (48, 122) | 1×3 | 128 | s | P1 | Poste urbano com braço para a rua (+A) e luminária apagada |
| objeto | `hidrante` | - | 32×31 | (16, 15) | 1×1 | 22 | s | P1 | Hidrante (amarelo âmbar, sem vermelho) |
| objeto | `caixa_correio` | x/y | 32×47 | (16, 31) | 1×1 | 37 | s | P1 | Caixa de correio no poste, bandeira âmbar |
| objeto | `caixa_correio_aberta` | x/y | 64×63 | (32, 31) | 2×2 | 37 | s | P2 | Caixa de correio aberta com cartas no chão |
| objeto | `cerca_madeira` | x/y | 48×51 | (16, 27) | 2×1 | 29 | s | P1 | Cerca de estacas branca (módulo de 2 células, mourão no início) |
| objeto | `cerca_madeira_quebrada` | x/y | 64×59 | (32, 27) | 2×2 | 29 | s | P1 | Cerca de estacas quebrada |
| objeto | `cerca_madeira_fim` | x/y | 32×43 | (16, 27) | 1×1 | 29 | s | P1 | Mourão que fecha a cerca de estacas |
| objeto | `mala_tombada` | - | 32×21 | (16, 5) | 1×1 | 7 | n | P1 | Mala deitada no chão |
| objeto | `mala_tombada_b` | - | 32×21 | (16, 5) | 1×1 | 7 | n | P2 | Mala azul deitada no chão |
| objeto | `bolsa_viagem` | - | 48×28 | (16, 4) | 2×1 | 9 | n | P1 | Bolsa de viagem largada, roupa para fora |
| objeto | `pilar_cobertura` | - | 32×112 | (16, 96) | 1×1 | 100 | s | P1 | Pilar da cobertura das bombas (base zebrada) |
| telhado | `cobertura_posto` | - | 32×136 | (16, 120) | 1×1 | 120 | n | P1 | Cobertura das bombas (módulo; testeira branca e azul) (elevação 100) |
| telhado | `cobertura_posto_b` | - | 32×136 | (16, 120) | 1×1 | 120 | n | P2 | Cobertura com poça e sujeira (elevação 100) |
| telhado | `cobertura_posto_luz` | x/y | 32×136 | (16, 120) | 1×1 | 120 | n | P1 | Cobertura com luminária pendurada na borda +A (usar na borda da frente) (elevação 96) |
| objeto | `ilha_bombas` | x/y | 112×73 | (32, 17) | 5×2 | 25 | s | P1 | Ilha das bombas (borda zebrada, protetores) |
| objeto | `bomba` | x/y | 48×75 | (32, 51) | 1×2 | 56 | s | P1 | Bomba de combustível (visor e bicos em +A) (elevação 5, sobre `ilha_bombas`) |
| objeto | `bomba_mangueira` | x/y | 48×75 | (32, 51) | 1×2 | 56 | s | P1 | Bomba com um bico fora do suporte (mangueira desce para +A) (elevação 5, sobre `ilha_bombas`) |
| objeto | `mangueira_chao` | x/y | 96×48 | (32, 0) | 4×2 | 3 | n | P1 | Mangueira e bico largados no chão (sai da bomba_mangueira) |
| objeto | `placa_precos` | x/y | 80×215 | (16, 175) | 4×1 | 178 | s | P1 | Placa alta do posto com nome e preços (TEXTO_POSTO, PRECOS) |
| sobreposicao | `letreiro_loja` | x/y | 144×158 | (16, 86) | 8×1 | 88 | n | P1 | Faixa CONVENIÊNCIA na platibanda (mesmas células da parede) (elevação 68) |
| objeto | `compressor_ar` | - | 32×48 | (16, 32) | 1×1 | 36 | s | P1 | Compressor de ar (AR) com mangueira enrolada |
| objeto | `lixeira_posto` | - | 32×41 | (16, 25) | 1×1 | 29 | s | P1 | Lixeira do posto com toalhas de papel |
| objeto | `balde_rodo` | - | 32×42 | (16, 26) | 1×1 | 32 | n | P2 | Balde com rodo de limpar para-brisa |
| objeto | `bau_gelo` | x/y | 48×67 | (16, 43) | 2×1 | 44 | s | P1 | Baú de gelo da loja (GELO) |
| parede | `parede_loja_ext_lisa` | x/y | 32×108 | (16, 92) | 1×1 | 92 | s | P1 | Parede da loja de conveniência, face frente: lisa (bloco embaixo, pintura creme) |
| parede | `parede_loja_ext_vitrine` | x/y | 32×108 | (16, 92) | 1×1 | 92 | s | P1 | Parede da loja de conveniência, face frente: vitrine de vidro |
| parede | `parede_loja_ext_vitrine_cartaz` | x/y | 32×108 | (16, 92) | 1×1 | 92 | s | P1 | Parede da loja de conveniência, face frente: vitrine com cartaz colado |
| parede | `parede_loja_ext_vitrine_quebrada` | x/y | 32×108 | (16, 92) | 1×1 | 92 | s | P1 | Parede da loja de conveniência, face frente: vitrine quebrada |
| parede | `parede_loja_ext_porta` | x/y | 32×108 | (16, 92) | 1×1 | 92 | n | P1 | Parede da loja de conveniência, face frente: porta de vidro (24H) |
| parede | `parede_loja_ext_porta_fundos` | x/y | 32×108 | (16, 92) | 1×1 | 92 | n | P1 | Parede da loja de conveniência, face frente: porta de aço dos fundos |
| parede | `canto_loja_ext` | - | 32×108 | (16, 92) | 1×1 | 92 | s | P1 | Pilar de canto externo da loja |
| telhado | `telhado_loja` | - | 32×100 | (16, 84) | 1×1 | 84 | n | P1 | Laje da loja (manta e brita) (elevação 80) |
| telhado | `telhado_loja_b` | - | 32×100 | (16, 84) | 1×1 | 84 | n | P2 | Laje da loja com poça e lixo (elevação 80) |
| parede | `parede_loja_int_lisa` | x/y | 32×96 | (16, 80) | 1×1 | 80 | s | P1 | Parede da loja cheia (fundo do interior): lisa |
| parede | `parede_loja_int_porta` | x/y | 32×96 | (16, 80) | 1×1 | 80 | n | P1 | Parede da loja cheia (fundo do interior): porta fechada |
| parede | `parede_loja_int_porta_aberta` | x/y | 32×96 | (16, 80) | 1×1 | 80 | n | P1 | Parede da loja cheia (fundo do interior): porta aberta (folha girada para dentro, +A) |
| parede | `parede_loja_int_porta_banheiro` | x/y | 32×96 | (16, 80) | 1×1 | 80 | n | P1 | Parede da loja cheia (fundo do interior): porta do banheiro (placa WC) |
| parede | `parede_loja_int_porta_fundos` | x/y | 32×96 | (16, 80) | 1×1 | 80 | n | P1 | Parede da loja cheia (fundo do interior): porta de aço dos fundos (placa verde de saída) |
| parede | `parede_loja_int_janela_noite` | x/y | 32×96 | (16, 80) | 1×1 | 80 | s | P1 | Parede da loja cheia (fundo do interior): janela com luz de fora à noite (chuva) |
| parede | `parede_loja_int_janela_dia` | x/y | 32×96 | (16, 80) | 1×1 | 80 | s | P1 | Parede da loja cheia (fundo do interior): janela com luz de fora de dia (nublado) |
| parede | `parede_loja_int_janela_interna` | x/y | 32×96 | (16, 80) | 1×1 | 80 | s | P1 | Parede da loja cheia (fundo do interior): janela interna com persiana (sala do gerente <-> loja) |
| parede | `parede_loja_int_vitrine_noite` | x/y | 32×96 | (16, 80) | 1×1 | 80 | s | P1 | Parede da loja cheia (fundo do interior): vitrine vista de dentro, noite (contínua de célula em célula) |
| parede | `parede_loja_int_vitrine_dia` | x/y | 32×96 | (16, 80) | 1×1 | 80 | s | P1 | Parede da loja cheia (fundo do interior): vitrine vista de dentro, dia (contínua de célula em célula) |
| parede | `parede_loja_int_porta_vidro` | x/y | 32×96 | (16, 80) | 1×1 | 80 | n | P1 | Parede da loja cheia (fundo do interior): porta de vidro da entrada vista de dentro |
| parede | `parede_loja_int_cartazes` | x/y | 32×96 | (16, 80) | 1×1 | 80 | s | P1 | Parede da loja cheia (fundo do interior): cartazes de promoção |
| parede | `parede_loja_int_azulejo` | x/y | 32×96 | (16, 80) | 1×1 | 80 | s | P1 | Parede da loja cheia (fundo do interior), azulejo: lisa |
| parede | `parede_loja_int_azulejo_porta` | x/y | 32×96 | (16, 80) | 1×1 | 80 | n | P1 | Parede da loja cheia (fundo do interior), azulejo: porta fechada |
| parede | `parede_loja_int_azulejo_porta_aberta` | x/y | 32×96 | (16, 80) | 1×1 | 80 | n | P1 | Parede da loja cheia (fundo do interior), azulejo: porta aberta (folha girada para dentro, +A) |
| parede | `parede_loja_int_azulejo_porta_banheiro` | x/y | 32×96 | (16, 80) | 1×1 | 80 | n | P1 | Parede da loja cheia (fundo do interior), azulejo: porta do banheiro (placa WC) |
| parede | `parede_loja_corte_rodape` | x/y | 32×24 | (16, 8) | 1×1 | 8 | s | P1 | Parede da loja cortada (só o rodapé, 8 px): frente do mapa interno ou divisória |
| parede | `parede_loja_corte_rodape_porta` | x/y | 32×24 | (16, 8) | 1×1 | 8 | n | P1 | Parede da loja cortada (só o rodapé) com vão de porta e soleira |
| parede | `canto_loja_corte_rodape` | - | 32×24 | (16, 8) | 1×1 | 8 | s | P1 | Pilar que fecha o encontro de duas paredes cortadas da loja (só o rodapé) |
| parede | `parede_loja_corte_meia` | x/y | 32×40 | (16, 24) | 1×1 | 24 | s | P1 | Parede da loja cortada (meia altura, 24 px): frente do mapa interno ou divisória |
| parede | `parede_loja_corte_meia_porta` | x/y | 32×40 | (16, 24) | 1×1 | 24 | n | P1 | Parede da loja cortada (meia altura) com vão de porta e soleira |
| parede | `canto_loja_corte_meia` | - | 32×40 | (16, 24) | 1×1 | 24 | s | P1 | Pilar que fecha o encontro de duas paredes cortadas da loja (meia altura) |
| objeto | `gondola` | x/y | 64×78 | (16, 46) | 3×1 | 46 | s | P1 | Gôndola dupla com produtos (4 prateleiras dos dois lados) |
| objeto | `gondola_saqueada` | x/y | 64×78 | (16, 46) | 3×1 | 46 | s | P1 | Gôndola saqueada (quase vazia, produtos caídos) |
| objeto | `gondola_tombada` | x/y | 96×56 | (48, 8) | 3×3 | 12 | s | P1 | Gôndola tombada com produtos espalhados |
| objeto | `geladeira_bebidas` | x/y | 48×96 | (16, 72) | 2×1 | 72 | s | P1 | Geladeira de bebidas com 2 portas de vidro (BEBIDAS) |
| objeto | `geladeira_bebidas_aberta` | x/y | 64×104 | (32, 72) | 2×2 | 72 | s | P1 | Geladeira de bebidas com a porta aberta e prateleiras saqueadas |
| objeto | `balcao_loja` | x/y | 32×43 | (16, 27) | 1×1 | 28 | s | P1 | Balcão do caixa da loja (módulo, tampo em 28) |
| objeto | `balcao_loja_ponta` | x/y | 32×43 | (16, 27) | 1×1 | 28 | s | P1 | Ponta do balcão da loja (fecha em +L) |
| objeto | `caixa_loja` | - | 32×51 | (16, 35) | 1×1 | 40 | n | P1 | Caixa registradora com a gaveta aberta e só um curativo dentro (decisão 50) (elevação 28, sobre `balcao_loja`) |
| objeto | `expositor_balas` | - | 32×51 | (16, 35) | 1×1 | 37 | n | P2 | Expositor de balas no balcão (faltando caixas) (elevação 28, sobre `balcao_loja`) |
| objeto | `prateleira_cigarros` | x/y | 64×104 | (16, 72) | 3×1 | 72 | s | P1 | Armário de cigarros atrás do balcão (TABACARIA), maços faltando |
| objeto | `revisteiro` | x/y | 48×57 | (16, 33) | 2×1 | 34 | s | P1 | Revisteiro de arame com revistas |
| objeto | `estacao_cafe` | x/y | 48×67 | (16, 43) | 2×1 | 46 | s | P1 | Bancada do café: máquina, jarras, copos e sachês |
| objeto | `fardos_agua` | - | 32×31 | (16, 15) | 1×1 | 18 | s | P1 | Fardos de garrafas de água (estoque) |
| objeto | `cesta_compras` | - | 32×19 | (16, 3) | 1×1 | 8 | n | P1 | Cesta de compras largada no chão |
| objeto | `mesa_escritorio` | x/y | 48×56 | (16, 32) | 2×1 | 35 | s | P1 | Mesa do gerente: monitor, teclado, papéis, caneca, gaveta aberta |
| objeto | `radio_comunicacao` | x/y | 32×54 | (16, 38) | 1×1 | 46 | n | P1 | Rádio de comunicação com microfone de mesa (mensagem oficial, decisão 50) (elevação 26, sobre `mesa_escritorio`) |
| objeto | `cadeira_escritorio` | x/y | 32×46 | (16, 30) | 1×1 | 32 | s | P1 | Cadeira giratória do escritório |
| objeto | `arquivo` | x/y | 32×59 | (16, 43) | 1×1 | 44 | s | P1 | Arquivo de aço de 4 gavetas |
| objeto | `arquivo_aberto` | x/y | 32×59 | (16, 43) | 1×1 | 44 | s | P1 | Arquivo com uma gaveta aberta (pastas) |
| objeto | `cofre` | x/y | 32×40 | (16, 24) | 1×1 | 26 | s | P1 | Cofre de aço com segredo (fechado) |
| objeto | `quadro_avisos` | x/y | 48×76 | (16, 52) | 2×1 | 54 | n | P1 | Quadro de avisos de cortiça com escala e recados (elevação 30) |

## 10. Bairro e igreja por fora (T-094)

Decisão 56 (ruas do M6). Mesmo gerador, formato e escala; peças novas têm `"tarefa": "T-094"` no manifesto. Nenhuma peça existente mudou (PNG e manifesto idênticos). **Paleta sem cores novas** (41); sem vermelho: tijolo em laranja queimado e terra, giroflex azul e âmbar, vitrais âmbar/azul/verde. Textos em pt-BR, tirados do rascunho do AG06 (`data/i18n/ruas_pt_BR.json`, T-093) e fáceis de trocar: `IGREJA DA COLINA / PORTAS ABERTAS` (`TEXTO_IGREJA` ou `--igreja "L1|L2"`), placas de rua em `PLACAS_RUA`, `EVACUAÇÃO / SIGA PARA A PRAÇA` (`TEXTO_EVACUACAO`), `ÁGUA IMPRÓPRIA / NÃO BEBER` (`TEXTO_AGUA`), `POLÍCIA`. Moradores com traços genéricos (ajustar quando a T-093 fechar): balanço e bicicletas, cadeira de balanço na varanda, galões de água, casa barricada, caixas de mudança (`caixas_pilha`, `caixa_papelao`), vasos, farda no varal e casinha de cachorro vazia.

- **7 casas** (`CASAS` no gerador), cada uma uma família de paredes de fora `parede_{casa}_ext_{tipo}` (x/y) + `canto_{casa}_ext` + telhado, na convenção das outras paredes (bloco na borda de trás da célula; a fachada vai na linha da frente, a lateral na coluna da direita):

  | Casa | Andares (altura) | Revestimento | Acabamento / porta | Telhado (fundo) | Extras |
  |---|---|---|---|---|---|
  | `casa_azul` | 1 (76) | tábuas horizontais azuis | branco, venezianas; porta amarela | asfalto escuro (8) | varanda branca |
  | `casa_tijolo` | 2 (152) | tijolo aparente, vergas de concreto | concreto; porta verde com vidro | ardósia azul (8) | garagem, chaminé de tijolo |
  | `casa_branca` | 2 (152) | tábuas brancas | verde, venezianas; porta de madeira com bandeira | telha marrom (9) | |
  | `casa_chale` | 1 (76) | base de pedra + tábuas verticais marrons | creme; porta com vidro | chapa verde íngreme (8) | chaminé de pedra |
  | `casa_reboco` | 1 (86, platibanda) | reboco cinza | grafite; porta azul moderna | laje (por célula, elev. 76) | garagem |
  | `casa_verde` | 1 (76) | escamas verdes | creme, venezianas; porta creme | cerâmica (7) | |
  | `casa_velha` | 2 (152) | tábuas verticais creme descascadas | marrom | asfalto remendado com musgo (8) | |

  Tipos de parede: `lisa`, `porta` (degrau e luminária), `porta_aberta`, `porta_fundos`, `porta_tabuas`, `janela`, `janela_quebrada`, `tabuas` (janela tapada) e, nas casas com garagem, `garagem`/`garagem_aberta` (contínuas de célula em célula; use 3 seguidas). Nos sobrados o tipo vale para o térreo e o andar de cima recebe janela (ou tábuas/lisa). Portas não são sólidas (`porta_tabuas` é).
- **Telhados de duas águas:** `telhado_{casa}` (e `_b`, variação para alternar e quebrar a repetição) é um módulo de 1 célula ao longo de L com o fundo da casa em A (tabela acima), `elevacao` = altura da parede. Com a `_x` (cumeeira ao longo de x) coloque um módulo por célula da linha de trás (j0) e o oitão aparece na lateral +x; com a `_y` (cumeeira ao longo de y) um por célula da coluna da esquerda (i0) e o **oitão fica na frente** — então a largura da casa tem de ser igual ao fundo do módulo. `chamine_{casa}` vai na célula logo à direita da parede lateral (+x), no meio do oitão.
- **Varanda:** chão `chao_deck_x/_y`, `varanda_cobertura(_metal)` (1×3, encosta na fachada: mesma célula da parede, camada `telhado`, elevação 64), `varanda_coluna(_madeira)` na borda da frente da 3ª célula, `varanda_guarda_corpo(_madeira)` e `cadeira_balanco`.
- **Pátios:** cercas `cerca_ripas` (alta, privacidade) com `_portao`, `_portao_aberto` e `_fim`; `cerca_madeira_portao(_aberto)` para a cerca de estacas da T-084; `muro_baixo` + `muro_pilar(_b)` + `portao_ferro(_aberto)`; `cerca_viva(_falha)`. Objetos: `varal`, `varal_uniforme`, `balanco`, `escorregador`, `caixa_areia`, `decal_brinquedos`, `decal_bicicleta(_infantil)`, `churrasqueira`, `churrasqueira_tijolo`, `galpao`, `galpao_metal`, `casinha_cachorro`, `lixeira_rodas_{verde,azul,cinza}` e `_tombada`, `caixa_correio_tijolo`, `caixa_correio_casinha` (+ as da T-084), `mesa_jardim`, `cadeira_jardim(_tombada)`, `vaso_planta_ext`, `vasos_flores`, `cortador_grama`, `piscina_inflavel`, `galoes_agua`, `canteiro`, `arbusto_jardim`. Chão: `chao_entrada(_b)` (garagem), `chao_caminho` (pedras até a porta), gramados da T-084.
- **Rua:** reusa asfalto, calçada, meio-fio, `poste_rua`, `hidrante`, barreiras, cavaletes e carros da T-066/T-084. Novas: `chao_faixa_pedestre_x/_y` (na rua ao longo de x use a `_x`), `placa_{rua}` (placa verde de nome de rua, x/y), `placa_evacuacao`, `placa_agua`, `arvore_c`, `arvore_d`.
- **Viatura:** `carro_policia` (7×3) e `carro_policia_aberto` (7×5, porta do motorista aberta para +A; é a interagível da pistola, decisão 52). Branca, faixa azul com `POLÍCIA`, giroflex apagado azul e âmbar, para-choque de impulsão.
- **Igreja:** paredes `parede_igreja_ext_{lisa,janela,janela_quebrada,tabuas,contraforte,porta,rosacea}` (130 px, pedra clara, vitrais ogivais), porta dupla em 2 células `porta_dupla_esq` + `_dir` (esq na célula de coordenada menor), com rosácea em cima, e a versão aberta `porta_dupla_aberta_esq/_dir` (folhas para dentro, luz de velas: "Tem luz lá dentro"); `canto_igreja_ext` com cunhais; `telhado_igreja` (ardósia, 1 × 10 de fundo; com a `_y` o oitão de pedra fica na fachada, nave de 10 células de largura); `torre_igreja` (3×3, ~14 m: relógio parado, sino, flecha e cruz; ao lado da fachada); adro `chao_adro(_b)`, `grade_ferro` + `portao_ferro_aberto`, `placa_igreja`, `banco_adro`, `poste_lampiao`.
- **Prévias** (`--previa`): `bairro_rua` (4 casas de frente para a rua, varanda, garagem, cercas, viatura aberta), `bairro_rua_sem_telhado`, `bairro_quintais` (fundos de 3 casas com os pátios), `igreja` e `folha_bairro_x2.png`, sempre com o protagonista.
- **Não feito aqui:** mapa (T-096). Interiores das casas e da igreja: seção 11 (T-095).

| Camada | Peça | Or. | Tamanho | Âncora | Células | Altura | Sól. | Prior. | Descrição |
|---|---|---|---|---|---|---|---|---|---|
| chao | `chao_entrada` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Entrada de garagem: placas de concreto com grama nas juntas |
| chao | `chao_entrada_b` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Entrada de garagem com mancha de óleo |
| chao | `chao_caminho` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Caminho de pedras chatas na grama (até a porta) |
| chao | `chao_deck` | x/y | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Deck de madeira da varanda (tábuas ao longo de L) |
| chao | `chao_adro` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Adro da igreja: lajotas de pedra |
| chao | `chao_adro_b` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Adro com musgo nas juntas |
| chao | `chao_faixa_pedestre` | x/y | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Faixa de pedestre: 1 listra por célula ao longo de L (na rua ao longo de x use a _x) |
| decoracao | `decal_brinquedos` | - | 64×32 | (32, 0) | 2×2 | 0 | n | P1 | Brinquedos espalhados na grama (bola, blocos, boneco) |
| decoracao | `decal_bicicleta` | - | 48×24 | (16, 0) | 2×1 | 0 | n | P1 | Bicicleta caída no chão |
| decoracao | `decal_bicicleta_infantil` | - | 48×24 | (16, 0) | 2×1 | 0 | n | P1 | Bicicleta infantil caída (rodinhas) |
| parede | `parede_casa_azul_ext_lisa` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Casa (1 andar, tábuas azuis, venezianas brancas, porta amarela), face frente: lisa |
| parede | `parede_casa_azul_ext_porta` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P1 | Casa (1 andar, tábuas azuis, venezianas brancas, porta amarela), face frente: porta da frente (degrau, luminária) |
| parede | `parede_casa_azul_ext_porta_aberta` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P2 | Casa (1 andar, tábuas azuis, venezianas brancas, porta amarela), face frente: porta aberta (folha para dentro) |
| parede | `parede_casa_azul_ext_porta_fundos` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P2 | Casa (1 andar, tábuas azuis, venezianas brancas, porta amarela), face frente: porta dos fundos/cozinha |
| parede | `parede_casa_azul_ext_porta_tabuas` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P2 | Casa (1 andar, tábuas azuis, venezianas brancas, porta amarela), face frente: porta pregada com tábuas |
| parede | `parede_casa_azul_ext_janela` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Casa (1 andar, tábuas azuis, venezianas brancas, porta amarela), face frente: janela |
| parede | `parede_casa_azul_ext_janela_quebrada` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P2 | Casa (1 andar, tábuas azuis, venezianas brancas, porta amarela), face frente: janela quebrada |
| parede | `parede_casa_azul_ext_tabuas` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P2 | Casa (1 andar, tábuas azuis, venezianas brancas, porta amarela), face frente: janela tapada com tábuas |
| parede | `canto_casa_azul_ext` | - | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Canto externo da casa azul |
| telhado | `telhado_casa_azul` | x/y | 160×160 | (136, 88) | 1×8 | 120 | n | P1 | Telhado de duas águas da casa azul (asfalto), módulo de 1 célula x 8 de fundo; a _y vira oitão para a frente (elevação 76) |
| telhado | `telhado_casa_azul_b` | x/y | 160×160 | (136, 88) | 1×8 | 120 | n | P1 | Variação do telhado da casa azul (alternar com o módulo comum para quebrar a repetição) (elevação 76) |
| parede | `parede_casa_tijolo_ext_lisa` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P1 | Casa (sobrado de tijolo aparente, vergas de concreto, porta verde, garagem), face frente: lisa |
| parede | `parede_casa_tijolo_ext_porta` | x/y | 32×168 | (16, 152) | 1×1 | 152 | n | P1 | Casa (sobrado de tijolo aparente, vergas de concreto, porta verde, garagem), face frente: porta da frente (degrau, luminária) |
| parede | `parede_casa_tijolo_ext_porta_aberta` | x/y | 32×168 | (16, 152) | 1×1 | 152 | n | P2 | Casa (sobrado de tijolo aparente, vergas de concreto, porta verde, garagem), face frente: porta aberta (folha para dentro) |
| parede | `parede_casa_tijolo_ext_porta_fundos` | x/y | 32×168 | (16, 152) | 1×1 | 152 | n | P2 | Casa (sobrado de tijolo aparente, vergas de concreto, porta verde, garagem), face frente: porta dos fundos/cozinha |
| parede | `parede_casa_tijolo_ext_porta_tabuas` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P2 | Casa (sobrado de tijolo aparente, vergas de concreto, porta verde, garagem), face frente: porta pregada com tábuas |
| parede | `parede_casa_tijolo_ext_janela` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P1 | Casa (sobrado de tijolo aparente, vergas de concreto, porta verde, garagem), face frente: janela |
| parede | `parede_casa_tijolo_ext_janela_quebrada` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P2 | Casa (sobrado de tijolo aparente, vergas de concreto, porta verde, garagem), face frente: janela quebrada |
| parede | `parede_casa_tijolo_ext_tabuas` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P2 | Casa (sobrado de tijolo aparente, vergas de concreto, porta verde, garagem), face frente: janela tapada com tábuas |
| parede | `parede_casa_tijolo_ext_garagem` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P2 | Casa (sobrado de tijolo aparente, vergas de concreto, porta verde, garagem), face frente: porta de garagem (contínua de célula em célula) |
| parede | `parede_casa_tijolo_ext_garagem_aberta` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P2 | Casa (sobrado de tijolo aparente, vergas de concreto, porta verde, garagem), face frente: garagem meio aberta |
| parede | `canto_casa_tijolo_ext` | - | 32×168 | (16, 152) | 1×1 | 152 | s | P1 | Canto externo da casa tijolo |
| telhado | `telhado_casa_tijolo` | x/y | 160×233 | (136, 161) | 1×8 | 192 | n | P1 | Telhado de duas águas da casa tijolo (ardosia), módulo de 1 célula x 8 de fundo; a _y vira oitão para a frente (elevação 152) |
| telhado | `telhado_casa_tijolo_b` | x/y | 160×233 | (136, 161) | 1×8 | 192 | n | P1 | Variação do telhado da casa tijolo (alternar com o módulo comum para quebrar a repetição) (elevação 152) |
| objeto | `chamine_casa_tijolo` | - | 32×218 | (16, 202) | 1×1 | 208 | s | P1 | Chaminé de tijolo encostada no oitão da casa tijolo (célula fora da parede +x) |
| parede | `parede_casa_branca_ext_lisa` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P1 | Casa (sobrado de madeira branca, venezianas verdes, porta de madeira com bandeira), face frente: lisa |
| parede | `parede_casa_branca_ext_porta` | x/y | 32×168 | (16, 152) | 1×1 | 152 | n | P1 | Casa (sobrado de madeira branca, venezianas verdes, porta de madeira com bandeira), face frente: porta da frente (degrau, luminária) |
| parede | `parede_casa_branca_ext_porta_aberta` | x/y | 32×168 | (16, 152) | 1×1 | 152 | n | P2 | Casa (sobrado de madeira branca, venezianas verdes, porta de madeira com bandeira), face frente: porta aberta (folha para dentro) |
| parede | `parede_casa_branca_ext_porta_fundos` | x/y | 32×168 | (16, 152) | 1×1 | 152 | n | P2 | Casa (sobrado de madeira branca, venezianas verdes, porta de madeira com bandeira), face frente: porta dos fundos/cozinha |
| parede | `parede_casa_branca_ext_porta_tabuas` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P2 | Casa (sobrado de madeira branca, venezianas verdes, porta de madeira com bandeira), face frente: porta pregada com tábuas |
| parede | `parede_casa_branca_ext_janela` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P1 | Casa (sobrado de madeira branca, venezianas verdes, porta de madeira com bandeira), face frente: janela |
| parede | `parede_casa_branca_ext_janela_quebrada` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P2 | Casa (sobrado de madeira branca, venezianas verdes, porta de madeira com bandeira), face frente: janela quebrada |
| parede | `parede_casa_branca_ext_tabuas` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P2 | Casa (sobrado de madeira branca, venezianas verdes, porta de madeira com bandeira), face frente: janela tapada com tábuas |
| parede | `canto_casa_branca_ext` | - | 32×168 | (16, 152) | 1×1 | 152 | s | P1 | Canto externo da casa branca |
| telhado | `telhado_casa_branca` | x/y | 176×249 | (152, 169) | 1×9 | 204 | n | P1 | Telhado de duas águas da casa branca (marrom), módulo de 1 célula x 9 de fundo; a _y vira oitão para a frente (elevação 152) |
| telhado | `telhado_casa_branca_b` | x/y | 176×249 | (152, 169) | 1×9 | 204 | n | P1 | Variação do telhado da casa branca (alternar com o módulo comum para quebrar a repetição) (elevação 152) |
| parede | `parede_casa_chale_ext_lisa` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Casa (chalé: base de pedra, tábuas verticais marrons, telhado verde íngreme), face frente: lisa |
| parede | `parede_casa_chale_ext_porta` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P1 | Casa (chalé: base de pedra, tábuas verticais marrons, telhado verde íngreme), face frente: porta da frente (degrau, luminária) |
| parede | `parede_casa_chale_ext_porta_aberta` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P2 | Casa (chalé: base de pedra, tábuas verticais marrons, telhado verde íngreme), face frente: porta aberta (folha para dentro) |
| parede | `parede_casa_chale_ext_porta_fundos` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P2 | Casa (chalé: base de pedra, tábuas verticais marrons, telhado verde íngreme), face frente: porta dos fundos/cozinha |
| parede | `parede_casa_chale_ext_porta_tabuas` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P2 | Casa (chalé: base de pedra, tábuas verticais marrons, telhado verde íngreme), face frente: porta pregada com tábuas |
| parede | `parede_casa_chale_ext_janela` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Casa (chalé: base de pedra, tábuas verticais marrons, telhado verde íngreme), face frente: janela |
| parede | `parede_casa_chale_ext_janela_quebrada` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P2 | Casa (chalé: base de pedra, tábuas verticais marrons, telhado verde íngreme), face frente: janela quebrada |
| parede | `parede_casa_chale_ext_tabuas` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P2 | Casa (chalé: base de pedra, tábuas verticais marrons, telhado verde íngreme), face frente: janela tapada com tábuas |
| parede | `canto_casa_chale_ext` | - | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Canto externo da casa chale |
| telhado | `telhado_casa_chale` | x/y | 160×189 | (136, 117) | 1×8 | 148 | n | P1 | Telhado de duas águas da casa chale (metal verde), módulo de 1 célula x 8 de fundo; a _y vira oitão para a frente (elevação 76) |
| telhado | `telhado_casa_chale_b` | x/y | 160×189 | (136, 117) | 1×8 | 148 | n | P1 | Variação do telhado da casa chale (alternar com o módulo comum para quebrar a repetição) (elevação 76) |
| objeto | `chamine_casa_chale` | - | 32×174 | (16, 158) | 1×1 | 164 | s | P1 | Chaminé de pedra encostada no oitão da casa chale (célula fora da parede +x) |
| parede | `parede_casa_reboco_ext_lisa` | x/y | 32×102 | (16, 86) | 1×1 | 86 | s | P1 | Casa (térrea de reboco cinza, laje com platibanda, porta azul, garagem), face frente: lisa |
| parede | `parede_casa_reboco_ext_porta` | x/y | 32×102 | (16, 86) | 1×1 | 86 | n | P1 | Casa (térrea de reboco cinza, laje com platibanda, porta azul, garagem), face frente: porta da frente (degrau, luminária) |
| parede | `parede_casa_reboco_ext_porta_aberta` | x/y | 32×102 | (16, 86) | 1×1 | 86 | n | P2 | Casa (térrea de reboco cinza, laje com platibanda, porta azul, garagem), face frente: porta aberta (folha para dentro) |
| parede | `parede_casa_reboco_ext_porta_fundos` | x/y | 32×102 | (16, 86) | 1×1 | 86 | n | P2 | Casa (térrea de reboco cinza, laje com platibanda, porta azul, garagem), face frente: porta dos fundos/cozinha |
| parede | `parede_casa_reboco_ext_porta_tabuas` | x/y | 32×102 | (16, 86) | 1×1 | 86 | s | P2 | Casa (térrea de reboco cinza, laje com platibanda, porta azul, garagem), face frente: porta pregada com tábuas |
| parede | `parede_casa_reboco_ext_janela` | x/y | 32×102 | (16, 86) | 1×1 | 86 | s | P1 | Casa (térrea de reboco cinza, laje com platibanda, porta azul, garagem), face frente: janela |
| parede | `parede_casa_reboco_ext_janela_quebrada` | x/y | 32×102 | (16, 86) | 1×1 | 86 | s | P2 | Casa (térrea de reboco cinza, laje com platibanda, porta azul, garagem), face frente: janela quebrada |
| parede | `parede_casa_reboco_ext_tabuas` | x/y | 32×102 | (16, 86) | 1×1 | 86 | s | P2 | Casa (térrea de reboco cinza, laje com platibanda, porta azul, garagem), face frente: janela tapada com tábuas |
| parede | `parede_casa_reboco_ext_garagem` | x/y | 32×102 | (16, 86) | 1×1 | 86 | s | P2 | Casa (térrea de reboco cinza, laje com platibanda, porta azul, garagem), face frente: porta de garagem (contínua de célula em célula) |
| parede | `parede_casa_reboco_ext_garagem_aberta` | x/y | 32×102 | (16, 86) | 1×1 | 86 | s | P2 | Casa (térrea de reboco cinza, laje com platibanda, porta azul, garagem), face frente: garagem meio aberta |
| parede | `canto_casa_reboco_ext` | - | 32×102 | (16, 86) | 1×1 | 86 | s | P1 | Canto externo da casa reboco |
| telhado | `telhado_casa_reboco` | - | 32×96 | (16, 80) | 1×1 | 80 | n | P1 | Laje da casa de reboco (manta e brita) (elevação 76) |
| telhado | `telhado_casa_reboco_b` | - | 32×96 | (16, 80) | 1×1 | 80 | n | P2 | Laje da casa de reboco com poça (elevação 76) |
| parede | `parede_casa_verde_ext_lisa` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Casa (bangalô de escamas verdes, acabamento creme, telha cerâmica), face frente: lisa |
| parede | `parede_casa_verde_ext_porta` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P1 | Casa (bangalô de escamas verdes, acabamento creme, telha cerâmica), face frente: porta da frente (degrau, luminária) |
| parede | `parede_casa_verde_ext_porta_aberta` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P2 | Casa (bangalô de escamas verdes, acabamento creme, telha cerâmica), face frente: porta aberta (folha para dentro) |
| parede | `parede_casa_verde_ext_porta_fundos` | x/y | 32×92 | (16, 76) | 1×1 | 76 | n | P2 | Casa (bangalô de escamas verdes, acabamento creme, telha cerâmica), face frente: porta dos fundos/cozinha |
| parede | `parede_casa_verde_ext_porta_tabuas` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P2 | Casa (bangalô de escamas verdes, acabamento creme, telha cerâmica), face frente: porta pregada com tábuas |
| parede | `parede_casa_verde_ext_janela` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Casa (bangalô de escamas verdes, acabamento creme, telha cerâmica), face frente: janela |
| parede | `parede_casa_verde_ext_janela_quebrada` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P2 | Casa (bangalô de escamas verdes, acabamento creme, telha cerâmica), face frente: janela quebrada |
| parede | `parede_casa_verde_ext_tabuas` | x/y | 32×92 | (16, 76) | 1×1 | 76 | s | P2 | Casa (bangalô de escamas verdes, acabamento creme, telha cerâmica), face frente: janela tapada com tábuas |
| parede | `canto_casa_verde_ext` | - | 32×92 | (16, 76) | 1×1 | 76 | s | P1 | Canto externo da casa verde |
| telhado | `telhado_casa_verde` | x/y | 144×155 | (120, 91) | 1×7 | 119 | n | P1 | Telhado de duas águas da casa verde (ceramica), módulo de 1 célula x 7 de fundo; a _y vira oitão para a frente (elevação 76) |
| telhado | `telhado_casa_verde_b` | x/y | 144×155 | (120, 91) | 1×7 | 119 | n | P1 | Variação do telhado da casa verde (alternar com o módulo comum para quebrar a repetição) (elevação 76) |
| parede | `parede_casa_velha_ext_lisa` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P1 | Casa (sobrado velho de tábuas creme descascadas, telhado remendado), face frente: lisa |
| parede | `parede_casa_velha_ext_porta` | x/y | 32×168 | (16, 152) | 1×1 | 152 | n | P1 | Casa (sobrado velho de tábuas creme descascadas, telhado remendado), face frente: porta da frente (degrau, luminária) |
| parede | `parede_casa_velha_ext_porta_aberta` | x/y | 32×168 | (16, 152) | 1×1 | 152 | n | P2 | Casa (sobrado velho de tábuas creme descascadas, telhado remendado), face frente: porta aberta (folha para dentro) |
| parede | `parede_casa_velha_ext_porta_fundos` | x/y | 32×168 | (16, 152) | 1×1 | 152 | n | P2 | Casa (sobrado velho de tábuas creme descascadas, telhado remendado), face frente: porta dos fundos/cozinha |
| parede | `parede_casa_velha_ext_porta_tabuas` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P2 | Casa (sobrado velho de tábuas creme descascadas, telhado remendado), face frente: porta pregada com tábuas |
| parede | `parede_casa_velha_ext_janela` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P1 | Casa (sobrado velho de tábuas creme descascadas, telhado remendado), face frente: janela |
| parede | `parede_casa_velha_ext_janela_quebrada` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P2 | Casa (sobrado velho de tábuas creme descascadas, telhado remendado), face frente: janela quebrada |
| parede | `parede_casa_velha_ext_tabuas` | x/y | 32×168 | (16, 152) | 1×1 | 152 | s | P2 | Casa (sobrado velho de tábuas creme descascadas, telhado remendado), face frente: janela tapada com tábuas |
| parede | `canto_casa_velha_ext` | - | 32×168 | (16, 152) | 1×1 | 152 | s | P1 | Canto externo da casa velha |
| telhado | `telhado_casa_velha` | x/y | 160×247 | (136, 175) | 1×8 | 207 | n | P1 | Telhado de duas águas da casa velha (asfalto remendo), módulo de 1 célula x 8 de fundo; a _y vira oitão para a frente (elevação 152) |
| telhado | `telhado_casa_velha_b` | x/y | 160×247 | (136, 175) | 1×8 | 207 | n | P1 | Variação do telhado da casa velha (alternar com o módulo comum para quebrar a repetição) (elevação 152) |
| objeto | `varanda_coluna` | - | 32×76 | (16, 60) | 1×1 | 67 | s | P1 | Coluna branca da varanda (borda da frente da célula) |
| objeto | `varanda_coluna_madeira` | - | 32×76 | (16, 60) | 1×1 | 67 | s | P1 | Coluna de madeira da varanda |
| telhado | `varanda_cobertura` | x/y | 68×108 | (52, 76) | 1×3 | 76 | n | P1 | Cobertura da varanda (1 x 3, água única, beiral branco), encosta na fachada (elevação 64) |
| telhado | `varanda_cobertura_metal` | x/y | 68×108 | (52, 76) | 1×3 | 76 | n | P2 | Cobertura da varanda de chapa verde (elevação 64) |
| objeto | `varanda_guarda_corpo` | x/y | 32×34 | (16, 18) | 1×1 | 24 | s | P1 | Guarda-corpo branco da varanda (borda +A) |
| objeto | `varanda_guarda_corpo_madeira` | x/y | 32×34 | (16, 18) | 1×1 | 24 | s | P2 | Guarda-corpo de madeira |
| objeto | `cadeira_balanco` | x/y | 32×49 | (16, 33) | 1×1 | 36 | s | P1 | Cadeira de balanço com manta (varanda) |
| objeto | `cerca_ripas` | x/y | 48×70 | (16, 46) | 2×1 | 48 | s | P1 | Cerca alta de ripas (módulo de 2 células) |
| objeto | `cerca_ripas_portao` | x/y | 48×70 | (16, 46) | 2×1 | 48 | s | P1 | Portão da cerca de ripas (fechado) |
| objeto | `cerca_ripas_portao_aberto` | x/y | 80×86 | (48, 46) | 2×3 | 48 | n | P1 | Portão da cerca de ripas aberto para +A |
| objeto | `cerca_ripas_fim` | x/y | 32×62 | (16, 46) | 1×1 | 48 | s | P1 | Mourão que fecha a cerca de ripas |
| objeto | `cerca_madeira_portao` | x/y | 48×53 | (16, 29) | 2×1 | 31 | s | P1 | Portão da cerca de estacas (fechado) |
| objeto | `cerca_madeira_portao_aberto` | x/y | 64×61 | (32, 29) | 2×2 | 31 | n | P1 | Portão da cerca de estacas aberto |
| objeto | `muro_baixo` | x/y | 48×48 | (16, 24) | 2×1 | 25 | s | P1 | Mureta de tijolo com capa (2 células) |
| objeto | `muro_pilar` | - | 32×57 | (16, 41) | 1×1 | 47 | s | P1 | Pilar de tijolo com luminária (ponta da mureta, portão) |
| objeto | `muro_pilar_b` | - | 32×52 | (16, 36) | 1×1 | 37 | s | P2 | Pilar de tijolo sem luminária |
| objeto | `portao_ferro` | x/y | 48×53 | (16, 29) | 2×1 | 33 | s | P1 | Portão de ferro (2 células) |
| objeto | `portao_ferro_aberto` | x/y | 80×69 | (48, 29) | 2×3 | 33 | n | P1 | Portão de ferro aberto para +A |
| objeto | `cerca_viva` | x/y | 48×52 | (16, 28) | 2×1 | 32 | s | P1 | Cerca viva podada (2 células) |
| objeto | `cerca_viva_falha` | x/y | 48×53 | (16, 29) | 2×1 | 32 | n | P2 | Cerca viva com falha (dá para passar) |
| objeto | `varal` | x/y | 80×90 | (16, 50) | 4×1 | 52 | s | P1 | Varal com lençol e roupas (4 células) |
| objeto | `varal_uniforme` | x/y | 80×90 | (16, 50) | 4×1 | 52 | s | P1 | Varal com farda azul da polícia e cesto |
| objeto | `balanco` | x/y | 96×97 | (32, 49) | 4×2 | 57 | s | P1 | Balanço de cavalete, um assento torto |
| objeto | `escorregador` | x/y | 96×83 | (32, 35) | 4×2 | 40 | s | P1 | Escorregador (desce para +L) |
| objeto | `caixa_areia` | - | 64×38 | (32, 6) | 2×2 | 8 | n | P2 | Caixa de areia com balde e pá |
| objeto | `churrasqueira` | - | 32×41 | (16, 25) | 1×1 | 30 | s | P1 | Churrasqueira de bola com a tampa aberta |
| objeto | `churrasqueira_tijolo` | x/y | 48×69 | (16, 45) | 2×1 | 52 | s | P1 | Churrasqueira de tijolo com chaminé |
| objeto | `galpao` | x/y | 96×100 | (48, 52) | 3×3 | 62 | s | P1 | Galpão de madeira verde (porta dupla em +A, janela em +L) |
| objeto | `galpao_metal` | x/y | 80×84 | (32, 44) | 3×2 | 47 | s | P2 | Galpão de chapa azul com portas de correr |
| objeto | `casinha_cachorro` | x/y | 64×48 | (32, 16) | 2×2 | 23 | s | P1 | Casinha de cachorro vazia, tigela e corrente solta |
| objeto | `lixeira_rodas_verde` | - | 32×50 | (16, 34) | 1×1 | 36 | s | P1 | Lixeira de rodas (verde) |
| objeto | `lixeira_rodas_azul` | - | 32×50 | (16, 34) | 1×1 | 36 | s | P1 | Lixeira de rodas (azul) |
| objeto | `lixeira_rodas_cinza` | - | 32×50 | (16, 34) | 1×1 | 36 | s | P1 | Lixeira de rodas (cinza) |
| objeto | `lixeira_rodas_tombada` | x/y | 64×40 | (16, 8) | 3×1 | 12 | n | P1 | Lixeira de rodas tombada com lixo |
| objeto | `caixa_correio_tijolo` | x/y | 32×50 | (16, 34) | 1×1 | 35 | s | P1 | Caixa de correio em pilar de tijolo |
| objeto | `caixa_correio_casinha` | x/y | 32×50 | (16, 34) | 1×1 | 39 | s | P1 | Caixa de correio em forma de casinha |
| objeto | `mesa_jardim` | - | 64×78 | (32, 46) | 2×2 | 55 | s | P1 | Mesa redonda de jardim com guarda-sol |
| objeto | `cadeira_jardim` | x/y | 32×40 | (16, 24) | 1×1 | 26 | s | P1 | Cadeira de plástico branca (frente em +A) |
| objeto | `cadeira_jardim_tombada` | x/y | 32×24 | (16, 8) | 1×1 | 12 | n | P2 | Cadeira de plástico tombada |
| objeto | `vaso_planta_ext` | - | 32×29 | (16, 13) | 1×1 | 20 | s | P1 | Vaso de barro com planta |
| objeto | `vasos_flores` | x/y | 48×36 | (16, 12) | 2×1 | 18 | s | P1 | Vasos de barro em grupo (flores, folhagem, planta seca) |
| objeto | `cortador_grama` | x/y | 58×57 | (26, 33) | 2×1 | 28 | n | P2 | Cortador de grama largado (cabo para -L) |
| objeto | `piscina_inflavel` | - | 96×50 | (48, 2) | 3×3 | 10 | s | P2 | Piscina inflável com água turva e folhas |
| objeto | `galoes_agua` | x/y | 48×38 | (16, 14) | 2×1 | 18 | s | P1 | Galões de água fervida enfileirados |
| objeto | `canteiro` | x/y | 48×29 | (16, 5) | 2×1 | 12 | n | P1 | Canteiro de flores com borda de tijolo |
| objeto | `placa_rua_tilias` | x/y | 63×97 | (33, 81) | 1×1 | 76 | s | P1 | Placa de rua RUA DAS TÍLIAS (PLACAS_RUA) |
| objeto | `placa_rua_moinho` | x/y | 59×96 | (31, 80) | 1×1 | 76 | s | P1 | Placa de rua RUA DO MOINHO (PLACAS_RUA) |
| objeto | `placa_rua_igreja` | x/y | 59×96 | (31, 80) | 1×1 | 76 | s | P1 | Placa de rua RUA DA IGREJA (PLACAS_RUA) |
| objeto | `placa_travessa_fonte` | x/y | 75×100 | (39, 84) | 1×1 | 76 | s | P1 | Placa de rua TRAVESSA DA FONTE (PLACAS_RUA) |
| objeto | `placa_rua_alta` | x/y | 39×91 | (21, 75) | 1×1 | 76 | s | P1 | Placa de rua RUA ALTA (PLACAS_RUA) |
| objeto | `placa_evacuacao` | x/y | 96×101 | (16, 53) | 5×1 | 58 | s | P1 | Placa laranja da evacuação (TEXTO_EVACUACAO) |
| objeto | `placa_agua` | x/y | 80×93 | (16, 53) | 4×1 | 58 | s | P1 | Placa amarela de água imprópria (TEXTO_AGUA) |
| objeto | `arvore_c` | - | 124×144 | (62, 128) | 1×1 | 124 | s | P1 | Árvore grande de rua (copa larga) |
| objeto | `arvore_d` | - | 100×116 | (50, 100) | 1×1 | 96 | s | P2 | Árvore média amarelando |
| objeto | `arbusto_jardim` | - | 44×44 | (22, 28) | 1×1 | 26 | s | P1 | Arbusto de jardim |
| objeto | `carro_policia` | x/y | 160×99 | (48, 19) | 7×3 | 40 | s | P1 | Viatura da polícia fechada (POLÍCIA, giroflex) |
| objeto | `carro_policia_aberto` | x/y | 192×115 | (80, 19) | 7×5 | 40 | s | P1 | Viatura com a porta do motorista aberta (interagível: pistola, decisão 52); porta ocupa até A 70 |
| parede | `parede_igreja_ext_lisa` | x/y | 32×146 | (16, 130) | 1×1 | 130 | s | P1 | Igreja, face frente: lisa |
| parede | `parede_igreja_ext_janela` | x/y | 32×146 | (16, 130) | 1×1 | 130 | s | P1 | Igreja, face frente: vitral ogival (âmbar, azul, verde) |
| parede | `parede_igreja_ext_janela_quebrada` | x/y | 32×146 | (16, 130) | 1×1 | 130 | s | P1 | Igreja, face frente: vitral quebrado |
| parede | `parede_igreja_ext_tabuas` | x/y | 32×146 | (16, 130) | 1×1 | 130 | s | P1 | Igreja, face frente: vitral tapado com tábuas |
| parede | `parede_igreja_ext_contraforte` | x/y | 32×146 | (16, 130) | 1×1 | 130 | s | P1 | Igreja, face frente: com contraforte |
| parede | `parede_igreja_ext_porta` | x/y | 32×146 | (16, 130) | 1×1 | 130 | n | P1 | Igreja, face frente: porta lateral ogival |
| parede | `parede_igreja_ext_rosacea` | x/y | 32×146 | (16, 130) | 1×1 | 130 | s | P1 | Igreja, face frente: rosácea (vai no alto; parede lisa embaixo) |
| parede | `parede_igreja_ext_porta_dupla_esq` | x/y | 32×146 | (16, 130) | 1×1 | 130 | n | P1 | Igreja, face frente: porta dupla, metade esquerda (com a _dir: 2 células) |
| parede | `parede_igreja_ext_porta_dupla_dir` | x/y | 32×146 | (16, 130) | 1×1 | 130 | n | P1 | Igreja, face frente: porta dupla, metade direita |
| parede | `parede_igreja_ext_porta_dupla_aberta_esq` | x/y | 32×146 | (16, 130) | 1×1 | 130 | n | P1 | Igreja, face frente: porta dupla aberta, luz de velas lá dentro (metade esquerda) |
| parede | `parede_igreja_ext_porta_dupla_aberta_dir` | x/y | 32×146 | (16, 130) | 1×1 | 130 | n | P1 | Igreja, face frente: porta dupla aberta (metade direita) |
| parede | `canto_igreja_ext` | - | 32×146 | (16, 130) | 1×1 | 130 | s | P1 | Canto da igreja com cunhais |
| telhado | `telhado_igreja` | x/y | 192×266 | (168, 178) | 1×10 | 218 | n | P1 | Telhado de ardósia da nave, módulo de 1 célula x 10; a _y põe o oitão de pedra na frente (elevação 130) |
| objeto | `torre_igreja` | - | 100×399 | (50, 351) | 3×3 | 374 | s | P1 | Torre sineira: relógio parado, sino, flecha e cruz (3 x 3) |
| objeto | `placa_igreja` | x/y | 96×109 | (16, 61) | 5×1 | 63 | s | P1 | Quadro da igreja (TEXTO_IGREJA) |
| objeto | `banco_adro` | x/y | 64×57 | (16, 25) | 3×1 | 27 | s | P1 | Banco de madeira e ferro do adro (encosto em -A) |
| objeto | `poste_lampiao` | - | 32×106 | (16, 90) | 1×1 | 97 | s | P1 | Poste de ferro com lampião apagado |
| objeto | `grade_ferro` | x/y | 48×63 | (16, 39) | 2×1 | 40 | s | P1 | Gradil de ferro com pilarete de pedra (2 células) |

## 11. Interiores das casas e da igreja (T-095)

Decisões 44, 56 e 58; moradores e traços em `docs/narrativa.md` ("Casas das primeiras ruas"). Mesmo gerador, formato e escala; peças novas têm `"tarefa": "T-095"` no manifesto (417 PNG, total 1363). Nenhuma peça existente mudou (PNG e manifesto idênticos). **Paleta sem cores novas** (41); sem vermelho (velas e chamas em âmbar/branco). Prévias em `docs/arte/m6/`: `int_casas_a_x2` … `int_casas_d_x2`, `int_igreja_x2` e `folha_casas_x2` (sem as paredes); com `--previa` saem também os recortes ×3 e `folha_paredes_casas_x2`.

- **Paredes de dentro por casa** (a arquitetura interna segue a fachada da T-094): `parede_{casa}_int_{tipo}` (x/y, 76 px, bloco na borda de trás, como as `_int` da T-078) com os tipos `lisa`, `porta`, `porta_aberta`, `janela_noite`, `janela_dia`, `tabuas` (janela tapada por dentro, frestas de luz) e, com azulejo até 52 px (cozinha, banheiro), `azulejo`, `azulejo_porta`, `azulejo_porta_aberta`, `azulejo_janela_noite`, `azulejo_janela_dia`. Cortadas: `parede_{casa}_corte_{rodape|meia}[_porta]` e `canto_{casa}_corte_*`. Os nomes batem com `Map.wall/cut/divider/corner` de `scripts/mundo/gerar_interiores.py` (estilo = `casa_azul` etc.; `janela` vira o par `_noite`/`_dia`).

  | Casa (fachada) | Parede | Rodapé | Porta interna | Azulejo | Sugestão de família |
  |---|---|---|---|---|---|
  | `casa_azul` | papel listrado creme sobre lambri de madeira (friso marrom) | marrom 4 px | branca almofadada | creme, faixa azul | Holm (térrea, varanda, cadeira de balanço) |
  | `casa_tijolo` | pintura azul-acinzentada | branco 5 px | lisa de madeira escura | branco, faixa verde | Dunn (sobrado, garagem) |
  | `casa_branca` | creme sobre lambri branco, friso verde | branco 4 px | branca almofadada, batente verde | xadrez azul e branco | Aldin (sobrado, família) |
  | `casa_chale` | toda em lambri de madeira com nós | marrom escuro 5 px | rústica de tábuas, travessa em Z | creme e barro | Strand |
  | `casa_reboco` | branca lisa | grafite 3 px | lisa cinza, puxador de metal | cinza grande, sem faixa | Fenwick (casa nova, casal jovem) |
  | `casa_verde` | papel verde de raminhos sobre barrado creme | creme 5 px | creme almofadada | verde-claro, faixa creme | Quill |
  | `casa_velha` | papel antigo em losangos descascando, umidade | marrom 8 px | almofadada gasta | creme velho, trincas e falhas | Varga (sobrado velho, barricada) |

  A família de cada casa é do mapa (T-096/T-097/T-098); a tabela é só sugestão. A mobília de cada família funciona em qualquer casa.
- **Igreja por dentro:** `parede_igreja_int_{lisa, porta, porta_aberta, janela_noite, janela_dia, janela_quebrada, tabuas, coluna, via_sacra}` (130 px, reboco creme, barrado de pedra, cornija; vitrais ogivais com a luz de fora, apagados à noite) e `parede_igreja_corte_*` / `canto_igreja_corte_*`.
- **Escada dos sobrados:** `escada_casa` (6×2, encosta na parede de trás) sobe para **-L**: o pé fica na ponta +L (de frente para a câmera) e o topo na -L; corrimão em +A. No andar de cima, `escada_casa_descida` na mesma posição: o vão recortado no piso (degraus descendo para +L, escurecendo) com guarda-corpo em +A e na ponta +L; chega-se pela ponta -L. Esta peça tem `render` próprio no gerador (máscara do vão), mesma âncora/formato das outras.
- **Pisos:** assoalhos (`chao_assoalho`, `_escuro`, `_claro`), carpetes (`chao_carpete_bege`, `_azul`), `chao_linoleo`, `chao_terracota`, `chao_hidraulico`, `chao_porcelanato`; igreja `chao_igreja`, `chao_igreja_b` e `chao_igreja_tapete_x/_y` (passadeira do corredor). Reusam-se os da T-078 (`chao_cozinha`, `chao_banheiro`, tacos `chao_motel_recepcao`…).
- **Mobília comum:** sofás, poltronas, mesa de centro, estantes, racks com TV, lareiras de pedra e de tijolo (chaminé até o teto), abajur, porta-retratos, cortinas da janela da casa (z 20..58), armários de cozinha (módulo, tampo em 24), pias, fogões, geladeiras, armários aéreos, mesas de jantar, banheira, guarda-roupas, camas. Reusam-se vaso, pia, espelho, box, toalha, cômoda, criado-mudo, camas e decalques da T-078.
- **Traços das famílias:** Aldin (`beliche_meninos`, `bau_brinquedos`, `poster_foguete`, `escrivaninha`, `geladeira_desenhos`, `decal_tapete_estrada`, `decal_brinquedos_quarto`); Holm (`poltrona_manta`, `galoes_fileira`, `mesinha_remedios` com a agenda, `fogao_casa_panela`); Varga (`cama_hospitalar`, `suporte_soro`, `cadeira_rodas`, `barricada`, paredes `tabuas`); Fenwick (`caixas_mudanca`, `caixas_mudanca_fila`, `berco`, `trocador`, `carrinho_bebe`, `colchao_chao`); Quill (`pilhas_cadernos`, `escrivaninha_cadernos`, `planta_costela`, `planta_ficus`, `samambaia_pendurada`, `quadro_negro`); Dunn (`farda_cabide`, `armario_armas` aberto e vazio, `cama_cachorro`, `quadro_diploma`); Strand (`filtro_caseiro` sobre `armario_cozinha`, `mesa_cartas`, `garrafas_chao`, `decal_cartas`).
- **Igreja:** `banco_igreja(_cobertor)` (4×1, encosto em +A: o altar fica na parede do fundo), `altar` + `velas_altar` (sobre o altar), `castical`, `velas_chao`, `decal_cera`, `cruz_parede`, `pulpito`, `pia_batismal`, `estrado` (módulo 5 px, não sólido), `colchonete(_b)`, `decal_cobertores`, `garrafas_lacradas`, `caixas_doacao`; sacristia: `armario_sacristia`, `mesa_sacristia`, **`bau_igreja` / `bau_igreja_aberto`** (para a T-101).

Paredes (não listadas uma a uma): 7 casas × (11 tipos × x/y + 4 cortadas × x/y + 2 cantos) e igreja (9 tipos × x/y + 4 × x/y + 2 cantos). Demais peças:

| Camada | Peça | Or. | Tamanho | Âncora | Células | Altura | Sól. | Prior. | Descrição |
|---|---|---|---|---|---|---|---|---|---|
| chao | `chao_assoalho` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Assoalho de tábuas (ao longo de x) |
| chao | `chao_assoalho_escuro` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Assoalho escuro e gasto (casa velha) |
| chao | `chao_assoalho_claro` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Assoalho claro de pinho (chalé, casa verde) |
| chao | `chao_carpete_bege` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Carpete bege (quartos e salas) |
| chao | `chao_carpete_azul` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Carpete azul (quarto dos meninos) |
| chao | `chao_linoleo` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Linóleo xadrez creme e verde (cozinha) |
| chao | `chao_terracota` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Lajota de barro (cozinha, área) |
| chao | `chao_hidraulico` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Ladrilho hidráulico (cozinha e banheiro antigos) |
| chao | `chao_porcelanato` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Porcelanato cinza grande (casa de reboco) |
| chao | `chao_igreja` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Lajotas de pedra em xadrez da nave |
| chao | `chao_igreja_b` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Lajotas da nave sujas de barro (pegadas) |
| chao | `chao_igreja_tapete` | x/y | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Passadeira azul do corredor central (ao longo de L) |
| decoracao | `decal_tapete_oval` | - | 80×40 | (32, 0) | 3×2 | 0 | n | P1 | Tapete oval trançado (sala) |
| decoracao | `decal_tapete` | - | 96×48 | (48, 0) | 3×3 | 0 | n | P1 | Tapete retangular com barra e franja |
| decoracao | `decal_tapete_b` | - | 96×48 | (48, 0) | 3×3 | 0 | n | P2 | Tapete retangular azul |
| decoracao | `decal_tapete_estrada` | - | 80×40 | (32, 0) | 3×2 | 0 | n | P1 | Tapete de brincar com ruas (meninos) |
| decoracao | `decal_brinquedos_quarto` | - | 64×32 | (32, 0) | 2×2 | 0 | n | P1 | Carrinhos, blocos, lápis e desenhos no chão |
| decoracao | `decal_cartas` | - | 64×32 | (32, 0) | 2×2 | 0 | n | P1 | Cartas e envelopes espalhados |
| decoracao | `decal_cobertores` | - | 96×48 | (48, 0) | 3×3 | 0 | n | P1 | Cobertores e travesseiros no chão (dormiram aqui) |
| decoracao | `decal_cera` | - | 64×32 | (32, 0) | 2×2 | 0 | n | P1 | Pingos de cera e fósforos queimados |
| objeto | `escada_casa` | x/y | 128×156 | (32, 92) | 6×2 | 102 | s | P1 | Escada interna dos sobrados (6 x 2): sobe um andar para -L (pé na ponta +L); corrimão em +A |
| objeto | `escada_casa_descida` | x/y | 128×115 | (32, 20) | 6×2 | 30 | s | P1 | Vão da escada no andar de cima (mesma posição da escada_casa de baixo): entra-se pela ponta -L e os degraus descem para +L; guarda-corpo em +A e na ponta +L |
| objeto | `sofa` | x/y | 80×67 | (32, 27) | 3×2 | 30 | s | P1 | Sofá de 3 lugares verde |
| objeto | `sofa_b` | x/y | 80×67 | (32, 27) | 3×2 | 30 | s | P1 | Sofá de 3 lugares azul |
| objeto | `sofa_c` | x/y | 80×67 | (32, 27) | 3×2 | 30 | s | P2 | Sofá de 3 lugares marrom (couro gasto) |
| objeto | `poltrona_casa` | x/y | 32×41 | (16, 25) | 1×1 | 28 | s | P1 | Poltrona de sala |
| objeto | `poltrona_manta` | x/y | 32×41 | (16, 25) | 1×1 | 29 | s | P1 | Poltrona do idoso com manta xadrez e chinelos |
| objeto | `mesa_centro` | x/y | 48×32 | (16, 8) | 2×1 | 14 | s | P1 | Mesa de centro com revistas e caneca |
| objeto | `estante_livros` | x/y | 48×81 | (16, 57) | 2×1 | 59 | s | P1 | Estante de livros cheia |
| objeto | `estante_livros_b` | x/y | 48×81 | (16, 57) | 2×1 | 59 | s | P2 | Estante de livros com falhas |
| objeto | `rack_tv` | x/y | 48×52 | (16, 28) | 2×1 | 38 | s | P1 | Rack com TV de tubo |
| objeto | `rack_tv_plana` | x/y | 48×54 | (16, 30) | 2×1 | 35 | s | P1 | Rack baixo com TV de tela plana (casa nova) |
| objeto | `lareira_pedra` | x/y | 49×100 | (17, 75) | 2×1 | 76 | s | P1 | Lareira de pedra com chaminé até o teto, consolo e lenha |
| objeto | `lareira_tijolo` | x/y | 49×100 | (17, 75) | 2×1 | 76 | s | P1 | Lareira de tijolo com chaminé até o teto |
| objeto | `abajur_pe` | - | 32×59 | (16, 43) | 1×1 | 48 | n | P1 | Abajur de pé (apagado) |
| objeto | `quadros_familia` | x/y | 32×69 | (16, 53) | 1×1 | 55 | n | P1 | Porta-retratos de família na parede (elevação 34) |
| objeto | `cortina_casa` | x/y | 32×74 | (16, 58) | 1×1 | 60 | n | P1 | Cortinas creme abertas (janela das casas) (elevação 20) |
| objeto | `cortina_casa_b` | x/y | 32×74 | (16, 58) | 1×1 | 60 | n | P2 | Cortinas azuis abertas (elevação 20) |
| objeto | `armario_cozinha` | x/y | 32×38 | (16, 22) | 1×1 | 24 | s | P1 | Armário de cozinha de madeira com tampo (módulo) |
| objeto | `armario_cozinha_b` | x/y | 32×38 | (16, 22) | 1×1 | 24 | s | P1 | Armário de cozinha de fórmica verde (módulo) |
| objeto | `pia_casa` | x/y | 32×41 | (16, 25) | 1×1 | 30 | s | P1 | Pia da cozinha sobre o armário de madeira |
| objeto | `pia_casa_b` | x/y | 32×41 | (16, 25) | 1×1 | 30 | s | P1 | Pia da cozinha sobre o armário de fórmica |
| objeto | `fogao_casa` | x/y | 32×45 | (16, 29) | 1×1 | 31 | s | P1 | Fogão de 4 bocas com forno |
| objeto | `fogao_casa_panela` | x/y | 32×45 | (16, 29) | 1×1 | 33 | s | P1 | Fogão com panelão de água fervida (Holm) |
| objeto | `geladeira_casa` | x/y | 32×63 | (16, 47) | 1×1 | 50 | s | P1 | Geladeira de casa |
| objeto | `geladeira_desenhos` | x/y | 32×63 | (16, 47) | 1×1 | 50 | s | P1 | Geladeira com desenhos das crianças e ímãs (Aldin) |
| objeto | `armario_parede` | x/y | 32×74 | (16, 58) | 1×1 | 60 | n | P1 | Armário aéreo de madeira (elevação 40) |
| objeto | `armario_parede_b` | x/y | 32×74 | (16, 58) | 1×1 | 60 | n | P2 | Armário aéreo de fórmica verde (elevação 40) |
| objeto | `mesa_jantar` | - | 64×53 | (32, 21) | 2×2 | 25 | s | P1 | Mesa de jantar com 4 cadeiras e pratos |
| objeto | `mesa_jantar_toalha` | - | 64×53 | (32, 21) | 2×2 | 25 | s | P2 | Mesa de jantar com toalha |
| objeto | `banheira` | x/y | 48×38 | (16, 14) | 2×1 | 22 | s | P1 | Banheira esmaltada com torneira |
| objeto | `guarda_roupa` | x/y | 48×84 | (16, 60) | 2×1 | 62 | s | P1 | Guarda-roupa de 2 portas |
| objeto | `guarda_roupa_aberto` | x/y | 64×92 | (32, 60) | 2×2 | 62 | s | P1 | Guarda-roupa aberto, roupas penduradas e falhas |
| objeto | `cama_casal_b` | x/y | 96×76 | (48, 28) | 3×3 | 28 | s | P1 | Cama de casal (colcha azul) |
| objeto | `cama_solteiro_b` | x/y | 80×66 | (32, 26) | 3×2 | 26 | s | P1 | Cama de solteiro (colcha verde) |
| objeto | `beliche_meninos` | x/y | 80×96 | (32, 56) | 3×2 | 58 | s | P1 | Aldin: beliche dos meninos (azul), colchas e urso |
| objeto | `bau_brinquedos` | x/y | 32×42 | (16, 26) | 1×1 | 28 | s | P1 | Aldin: baú de brinquedos aberto (bola, robô, espada) |
| objeto | `poster_foguete` | x/y | 32×63 | (16, 47) | 1×1 | 50 | n | P1 | Aldin: pôster de foguete na parede (elevação 30) |
| objeto | `escrivaninha` | x/y | 48×47 | (16, 23) | 2×1 | 36 | s | P1 | Escrivaninha com desenhos, lápis de cor e luminária |
| objeto | `escrivaninha_cadernos` | x/y | 48×52 | (16, 28) | 2×1 | 36 | s | P1 | Quill: escrivaninha com pilhas de cadernos |
| objeto | `galoes_fileira` | x/y | 64×47 | (16, 15) | 3×1 | 18 | s | P1 | Holm: galões de água fervida em fileira dupla |
| objeto | `mesinha_remedios` | - | 32×36 | (16, 20) | 1×1 | 24 | s | P1 | Holm: mesinha com remédios, copo e agenda |
| objeto | `cama_hospitalar` | x/y | 80×72 | (32, 32) | 3×2 | 34 | s | P1 | Varga: cama hospitalar da avó acamada |
| objeto | `suporte_soro` | - | 32×72 | (16, 56) | 1×1 | 62 | n | P1 | Varga: suporte de soro (bolsa vazia) |
| objeto | `cadeira_rodas` | x/y | 32×45 | (16, 29) | 1×1 | 30 | s | P1 | Varga: cadeira de rodas vazia com manta |
| objeto | `barricada` | x/y | 48×72 | (16, 48) | 2×1 | 50 | s | P1 | Varga: móveis contra a porta (guarda-roupa, cômoda, mesa virada, tábuas) |
| objeto | `caixas_mudanca` | - | 32×42 | (16, 26) | 1×1 | 29 | s | P1 | Fenwick: pilha de caixas de mudança fechadas |
| objeto | `caixas_mudanca_fila` | x/y | 48×36 | (16, 12) | 2×1 | 22 | s | P1 | Fenwick: caixas de mudança em fila |
| objeto | `berco` | x/y | 48×62 | (16, 38) | 2×1 | 52 | s | P1 | Fenwick: berço montado com manta e móbile |
| objeto | `trocador` | x/y | 32×43 | (16, 27) | 1×1 | 31 | s | P1 | Fenwick: trocador com fraldas |
| objeto | `carrinho_bebe` | x/y | 32×38 | (16, 22) | 1×1 | 26 | s | P1 | Fenwick: carrinho de bebê |
| objeto | `colchao_chao` | x/y | 80×45 | (32, 5) | 3×2 | 11 | n | P1 | Fenwick: colchão no chão (cama ainda não montada) |
| objeto | `pilhas_cadernos` | - | 32×33 | (16, 17) | 1×1 | 19 | n | P1 | Quill: pilhas de cadernos dos alunos |
| objeto | `planta_costela` | - | 32×38 | (16, 22) | 1×1 | 29 | s | P1 | Quill: costela-de-adão em vaso de barro |
| objeto | `planta_ficus` | - | 32×62 | (16, 46) | 1×1 | 52 | s | P1 | Quill: fícus alto em vaso de barro |
| objeto | `samambaia_pendurada` | x/y | 32×85 | (16, 69) | 1×1 | 76 | n | P1 | Quill: samambaia pendurada no teto (perto da parede) (elevação 40) |
| objeto | `quadro_negro` | x/y | 32×62 | (16, 46) | 1×1 | 48 | n | P1 | Quill: quadro-negro pequeno com ABC e 2+2 (elevação 26) |
| objeto | `farda_cabide` | - | 32×74 | (16, 58) | 1×1 | 63 | s | P1 | Dunn: cabideiro com a farda, o quepe e os coturnos |
| objeto | `armario_armas` | x/y | 32×73 | (16, 54) | 1×1 | 56 | s | P1 | Dunn: armário de aço aberto, suportes vazios |
| objeto | `cama_cachorro` | - | 32×19 | (16, 3) | 1×1 | 6 | n | P1 | Dunn: caminha de cachorro vazia, tigela e coleira |
| objeto | `quadro_diploma` | x/y | 32×60 | (16, 44) | 1×1 | 46 | n | P1 | Dunn: diploma da academia e foto de farda (elevação 34) |
| objeto | `filtro_caseiro` | - | 32×60 | (16, 44) | 1×1 | 52 | n | P1 | Strand: filtro caseiro (garrafa com areia, carvão e pedras pingando no pote), sobre o armário (elevação 24, sobre `armario_cozinha`) |
| objeto | `mesa_cartas` | - | 64×60 | (32, 28) | 2×2 | 35 | s | P1 | Strand: mesa com garrafas de água, cartas e 2 cadeiras |
| objeto | `garrafas_chao` | - | 32×27 | (16, 11) | 1×1 | 13 | n | P1 | Strand: garrafas de água no chão |
| objeto | `banco_igreja` | x/y | 80×68 | (16, 28) | 4×1 | 34 | s | P1 | Banco da nave (encosto em +A: olha para o altar no fundo) |
| objeto | `banco_igreja_cobertor` | x/y | 80×68 | (16, 28) | 4×1 | 34 | s | P1 | Banco da nave com cobertor, travesseiro, mochila e garrafa |
| objeto | `altar` | x/y | 64×60 | (16, 28) | 3×1 | 28 | s | P1 | Altar de pedra com toalha (cruz bordada) |
| objeto | `velas_altar` | x/y | 64×76 | (16, 44) | 3×1 | 50 | n | P1 | Castiçais, velas acesas e livro aberto sobre o altar (elevação 28, sobre `altar`) |
| objeto | `castical` | - | 32×57 | (16, 41) | 1×1 | 49 | s | P1 | Castiçal alto de latão com vela acesa |
| objeto | `velas_chao` | - | 32×24 | (16, 8) | 1×1 | 15 | n | P1 | Velas acesas no chão sobre cera derretida |
| objeto | `cruz_parede` | x/y | 32×103 | (16, 87) | 1×1 | 92 | n | P1 | Cruz grande de madeira na parede do fundo (elevação 46) |
| objeto | `pulpito` | x/y | 32×48 | (16, 32) | 1×1 | 35 | s | P1 | Púlpito de madeira com a bíblia |
| objeto | `pia_batismal` | - | 32×38 | (16, 22) | 1×1 | 25 | s | P1 | Pia batismal de pedra com água |
| objeto | `estrado` | - | 32×21 | (16, 5) | 1×1 | 5 | n | P1 | Estrado de madeira do presbitério (módulo de 1 célula, 5 px) |
| objeto | `colchonete` | x/y | 48×27 | (16, 3) | 2×1 | 7 | n | P1 | Colchonete com cobertor e travesseiro |
| objeto | `colchonete_b` | x/y | 48×27 | (16, 3) | 2×1 | 7 | n | P2 | Colchonete verde |
| objeto | `garrafas_lacradas` | - | 32×44 | (16, 28) | 1×1 | 30 | s | P1 | Fardos de água lacrada (tampa azul) empilhados |
| objeto | `caixas_doacao` | - | 32×26 | (16, 10) | 1×1 | 13 | s | P1 | Caixa de doação com latas e cobertor dobrado |
| objeto | `armario_sacristia` | x/y | 48×86 | (16, 62) | 2×1 | 64 | s | P1 | Sacristia: armário de vestes com estola |
| objeto | `mesa_sacristia` | x/y | 48×51 | (16, 27) | 2×1 | 33 | s | P1 | Sacristia: mesa com cálice, livro, velas e jarra |
| objeto | `bau_igreja` | x/y | 48×37 | (16, 13) | 2×1 | 16 | s | P1 | Baú de madeira com cintas de ferro (baú da T-101), fechado |
| objeto | `bau_igreja_aberto` | x/y | 48×48 | (16, 24) | 2×1 | 26 | s | P1 | Baú da igreja aberto (tampa erguida, manta dentro) |


## 12. Centro (T-133)

Decisões 67, 72, 73 e 74 (M9, só de dia). Mesmo gerador, formato e escala; peças novas têm `"tarefa": "T-133"` no manifesto (408 peças com as orientações). Nenhuma peça existente mudou (PNG e manifesto idênticos). **Paleta sem cores novas** (41); sem vermelho. Textos em pt-BR, dos nomes aprovados (decisão 73, `data/i18n/centro_pt_BR.json`): letreiros das 5 lojas, `PLACAS_CENTRO`, `TEXTO_EMBARQUE`, `TEXTO_DELEGACIA`, `CENTRO`, `EVACUAÇÃO` e `ASHFORD` no ônibus, `ÔNIBUS` no ponto, `AVISO` na vitrine. Relógio da praça, do letreiro da lanchonete e da parede parados às 4h10 (`RELOGIO_HORA`).

- **5 fachadas** (`LOJAS` no gerador), família `parede_{loja}_ext_{tipo}` (x/y) + `canto_{loja}_ext`, na convenção das paredes de fora (bloco na borda de trás da célula; fachada na linha da frente, lateral na coluna da direita). Sem degrau para fora (a caixa fica na espessura da parede).

  | Loja (`{loja}`) | Altura | Revestimento | Caixilho / toldo | Letreiro (células) |
  |---|---|---|---|---|
  | `lareira` (Restaurante Lareira) | 160, 2 andares | tijolo | madeira escura, porta de madeira e vidro / verde e creme | RESTAURANTE / LAREIRA (5) |
  | `lanchonete_relogio` (Lanchonete do Relógio) | 96, térrea | creme, barrado azul, friso cromado | alumínio / azul e branco | LANCHONETE / DO RELÓGIO, apagado (âmbar escuro, decisão 75), com relógio (6) |
  | `padaria` (Padaria Aurora) | 160, 2 andares | reboco amarelo, venezianas verdes | verde / âmbar e creme | PADARIA / AURORA (4) |
  | `mercearia` (Mercearia da Praça) | 96, térrea | tábuas verdes | creme / marrom e creme | MERCEARIA / DA PRAÇA (5) |
  | `ferragens` (Ferragens Kell) | 160, 2 andares | reboco cinza, vergas | grafite / sem toldo | FERRAGENS / KELL (4) |

  Tipos: `lisa`, `vitrine` (contínua de célula em célula; o que se vê dentro muda por loja), `vitrine_quebrada`, `vitrine_cartaz` (AVISO colado: `aviso_vigilancia`), `porta` (vidro), `porta_aberta`, `porta_arrombada` (ferragens), `porta_fundos`, `janela`, `janela_quebrada`, `tabuas`, `grade` (grade de enrolar meio baixada: mercearia) e `grade_fechada`. Nos sobrados o andar de cima recebe janela (lisa/tábuas mantêm). Portas não são sólidas.
- **Letreiro** `letreiro_{loja}` (x/y, camada `sobreposicao`, elevação 60): vai na célula da parede onde começa, cobre `n` células da faixa (z 60–78). **Toldo** `toldo_{loja}` e `toldo_{loja}_rasgado` (x/y, 1 × 2, elevação 42): um por célula da fachada, sai 22 px para +A, abaixo do letreiro.
- **Lajes:** `telhado_centro_terrea(_b)` (elevação 84) e `telhado_centro_sobrado(_b)` (elevação 148), uma por célula, abaixo da platibanda.
- **Rua e praça:** `chao_calcada_centro(_b)` (calçada larga), `chao_praca(_b)` (mosaico de pedrinhas), `chao_paralelepipedo(_b)` (Rua das Pedras); reusa asfalto, meio-fio, `chao_faixa_pedestre_x/_y`, `poste_rua`, `hidrante`, carros e viatura, `mala_tombada`, `bolsa_viagem`, `carrinho_bebe`, `saco_lixo`, `lixeira_tombada`, `decal_papeis`.
- **Interiores:** cada loja tem `parede_{loja}_int_{lisa,porta,porta_aberta,janela_dia,tabuas,vitrine_dia,porta_vidro,azulejo,azulejo_porta,azulejo_porta_aberta,azulejo_janela_dia}`, `parede_{loja}_corte_{meia,rodape}(_porta)` e `canto_{loja}_corte_{meia,rodape}` (mesmas funções das casas da T-095; sem `janela_noite`: só de dia). A frente da loja por dentro é `vitrine_dia` + `porta_vidro`. Pisos: `chao_restaurante`, `chao_padaria`, `chao_mercearia`; reusa `chao_cozinha`, `chao_lanchonete`, `chao_concreto`, `chao_escritorio`.
  - Lareira: `mesa_posta`, `mesa_posta_b`, `faca_parede` (a faca, interagível) / `faca_parede_vazia` (depois de pegar), `quadro_cozinha` (bilhete_cozinha); reusa `fogao` (panela), `bancada_inox`, `pia_cozinha`, `chapa`, `geladeira`, `prateleira_cozinha`, `pratos_sujos`, `lareira_tijolo`.
  - Lanchonete do Relógio: `xicaras_balcao`, `caderno_balcao` (caderno_lanchonete), `relogio_parede`; reusa `balcao`, `banquinho`, `cabine`, `caixa_registradora`, `maquina_cafe`, `vitrine_tortas`, `menu_parede`, `jukebox`, `telefone_parede`.
  - Padaria: `forno_padaria`, `prateleira_pao`, `prateleira_pao_galoes`, `vitrine_padaria`, `mesa_farinha`, `sacos_farinha`, `decal_farinha` (com pegadas); diário: `mesa` + `bilhete`.
  - Mercearia: `gondola_garrafas` (só água da torneira), `caixote_frutas`, `balanca` (sobre `balcao_loja`); reusa `gondola_saqueada`, `gondola_tombada`, `balcao_loja`, `caixa_loja`, `decal_mercadoria`.
  - Ferragens: `prateleira_ferragens(_vazia)`, `painel_ferramentas` (contorno do que levaram), `carretel`, `latas_tinta`; escritório reusa `mesa_escritorio`, `radio_comunicacao` (o rádio da delegacia), `cadeira_escritorio`, `arquivo_aberto`, `quadro_avisos` (aviso_delegacia).
- **Faca de cozinha (item):** `faca_chao` (x/y), `faca_parede`; ícone de inventário `assets/ui/itens/faca_cozinha_16.png` e `faca_cozinha_32.png` (fundo transparente, contorno; `--icones <pasta>`). O desenho do HUD (`LoadoutUi.ICONS`) não mudou.
- **Prévias** (`--previa`): `centro_praca` (5 fachadas, rua, ônibus, praça), `centro_praca_sem_telhado`, `int_lareira`, `int_lojas_a` (lanchonete e padaria), `int_lojas_b` (mercearia e ferragens com escritório), `folha_centro_x2.png`, `folha_paredes_centro_x2.png`, `icone_faca_x8.png`. Cópias em `docs/arte/m9/`.
- **Não feito aqui:** mapa (T-134) e interiores como mapas (T-135).

| Camada | Peça | Or. | Tamanho | Âncora | Células | Altura | Sól. | Prior. | Descrição |
|---|---|---|---|---|---|---|---|---|---|
| sobreposicao | `letreiro_lareira` | x/y | 96×124 | (16, 76) | 5×1 | 78 | n | P1 | Letreiro RESTAURANTE / LAREIRA na faixa da fachada (5 células, mesmas células da parede) (elevação 60) |
| sobreposicao | `toldo_lareira` | x/y | 48×81 | (32, 57) | 1×2 | 59 | n | P1 | Toldo listrado de Restaurante Lareira (módulo de 1 célula; vai na célula da parede e sai 22 px para +A, sanefa a 42 px do chão) (elevação 42) |
| sobreposicao | `toldo_lareira_rasgado` | x/y | 48×81 | (32, 57) | 1×2 | 59 | n | P2 | Toldo rasgado de Restaurante Lareira (módulo de 1 célula; vai na célula da parede e sai 22 px para +A, sanefa a 42 px do chão) (elevação 42) |
| sobreposicao | `letreiro_lanchonete_relogio` | x/y | 112×132 | (16, 76) | 6×1 | 78 | n | P1 | Letreiro LANCHONETE / DO RELÓGIO na faixa da fachada (6 células, mesmas células da parede), apagado (âmbar escuro, decisão 75), com relógio às 4h10 (elevação 60) |
| sobreposicao | `toldo_lanchonete_relogio` | x/y | 48×81 | (32, 57) | 1×2 | 59 | n | P1 | Toldo listrado de Lanchonete do Relógio (módulo de 1 célula; vai na célula da parede e sai 22 px para +A, sanefa a 42 px do chão) (elevação 42) |
| sobreposicao | `toldo_lanchonete_relogio_rasgado` | x/y | 48×81 | (32, 57) | 1×2 | 59 | n | P2 | Toldo rasgado de Lanchonete do Relógio (módulo de 1 célula; vai na célula da parede e sai 22 px para +A, sanefa a 42 px do chão) (elevação 42) |
| sobreposicao | `letreiro_padaria` | x/y | 80×116 | (16, 76) | 4×1 | 78 | n | P1 | Letreiro PADARIA / AURORA na faixa da fachada (4 células, mesmas células da parede) (elevação 60) |
| sobreposicao | `toldo_padaria` | x/y | 48×81 | (32, 57) | 1×2 | 59 | n | P1 | Toldo listrado de Padaria Aurora (módulo de 1 célula; vai na célula da parede e sai 22 px para +A, sanefa a 42 px do chão) (elevação 42) |
| sobreposicao | `toldo_padaria_rasgado` | x/y | 48×81 | (32, 57) | 1×2 | 59 | n | P2 | Toldo rasgado de Padaria Aurora (módulo de 1 célula; vai na célula da parede e sai 22 px para +A, sanefa a 42 px do chão) (elevação 42) |
| sobreposicao | `letreiro_mercearia` | x/y | 96×124 | (16, 76) | 5×1 | 78 | n | P1 | Letreiro MERCEARIA / DA PRAÇA na faixa da fachada (5 células, mesmas células da parede) (elevação 60) |
| sobreposicao | `toldo_mercearia` | x/y | 48×81 | (32, 57) | 1×2 | 59 | n | P1 | Toldo listrado de Mercearia da Praça (módulo de 1 célula; vai na célula da parede e sai 22 px para +A, sanefa a 42 px do chão) (elevação 42) |
| sobreposicao | `toldo_mercearia_rasgado` | x/y | 48×81 | (32, 57) | 1×2 | 59 | n | P2 | Toldo rasgado de Mercearia da Praça (módulo de 1 célula; vai na célula da parede e sai 22 px para +A, sanefa a 42 px do chão) (elevação 42) |
| sobreposicao | `letreiro_ferragens` | x/y | 80×116 | (16, 76) | 4×1 | 78 | n | P1 | Letreiro FERRAGENS / KELL na faixa da fachada (4 células, mesmas células da parede) (elevação 60) |
| telhado | `telhado_centro_terrea` | - | 32×104 | (16, 88) | 1×1 | 88 | n | P1 | Laje das lojas térreas (manta e brita), abaixo da platibanda (elevação 84) |
| telhado | `telhado_centro_terrea_b` | - | 32×104 | (16, 88) | 1×1 | 88 | n | P2 | Laje das lojas térreas com poça e lixo (elevação 84) |
| telhado | `telhado_centro_sobrado` | - | 32×168 | (16, 152) | 1×1 | 152 | n | P1 | Laje das sobrados (manta e brita), abaixo da platibanda (elevação 148) |
| telhado | `telhado_centro_sobrado_b` | - | 32×168 | (16, 152) | 1×1 | 152 | n | P2 | Laje das sobrados com poça e lixo (elevação 148) |
| chao | `chao_calcada_centro` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Calçada larga de blocos de concreto (centro) |
| chao | `chao_calcada_centro_b` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Calçada de blocos gasta, bloco solto e mato |
| chao | `chao_praca` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Mosaico de pedrinhas da praça (ondas creme e grafite) |
| chao | `chao_praca_b` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Mosaico da praça com terra e folhas |
| chao | `chao_paralelepipedo` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Paralelepípedo de granito (Rua das Pedras) |
| chao | `chao_paralelepipedo_b` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Paralelepípedo com mato nas juntas |
| chao | `chao_restaurante` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Assoalho de tábuas estreitas avermelhadas (salão do restaurante) |
| chao | `chao_padaria` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Ladrilho miúdo creme e âmbar (padaria) |
| chao | `chao_mercearia` | - | 32×16 | (16, 0) | 1×1 | 0 | n | P1 | Vinílico creme e cinza gasto (mercearia) |
| decoracao | `decal_farinha` | - | 96×48 | (48, 0) | 3×3 | 0 | n | P1 | Farinha no chão com pegadas (padaria) |
| decoracao | `decal_cacos_vitrine` | - | 64×32 | (32, 0) | 2×2 | 0 | n | P1 | Cacos de vitrine na calçada (na frente da vitrine_quebrada) |
| decoracao | `decal_jornais` | - | 64×32 | (32, 0) | 2×2 | 0 | n | P1 | Jornais espalhados (banca, praça) |
| objeto | `relogio_praca` | - | 64×140 | (32, 108) | 2×2 | 122 | s | P1 | Relógio de rua da praça, parado às 4h10 (2 mostradores) |
| objeto | `chafariz` | - | 128×77 | (64, 13) | 4×4 | 42 | s | P1 | Chafariz de pedra com água parada e folhas (4 x 4) |
| objeto | `canteiro_praca` | - | 96×60 | (48, 12) | 3×3 | 31 | s | P1 | Canteiro de granito com arbusto podado (3 x 3) |
| objeto | `canteiro_praca_flores` | - | 96×55 | (48, 7) | 3×3 | 15 | s | P2 | Canteiro de granito com flores secas |
| objeto | `banco_praca` | x/y | 64×58 | (16, 26) | 3×1 | 28 | s | P1 | Banco de praça de ripas e ferro verde (encosto em -A) |
| objeto | `banco_praca_jornal` | x/y | 64×58 | (16, 26) | 3×1 | 28 | s | P1 | Banco de praça com o jornal (documento jornal_praca) |
| objeto | `ponto_onibus` | x/y | 96×110 | (32, 62) | 4×2 | 62 | s | P1 | Ponto de ônibus (4 x 2): vidro no fundo (-A), banco, ÔNIBUS |
| objeto | `onibus` | x/y | 320×239 | (64, 79) | 16×4 | 86 | s | P1 | Ônibus de evacuação abandonado (16 x 4): EVACUAÇÃO no letreiro, porta da frente aberta (+A, perto de +L), pneu murcho |
| objeto | `semaforo` | x/y | 64×124 | (48, 92) | 1×3 | 98 | s | P1 | Semáforo apagado: coluna na calçada, braço para +A sobre a rua |
| objeto | `banca_jornal` | x/y | 80×89 | (32, 49) | 3×2 | 49 | s | P1 | Banca de jornal de chapa verde, grade meio baixada, revistas (+A) |
| objeto | `sacos_lixo` | - | 64×39 | (32, 7) | 2×2 | 20 | n | P1 | Pilha de sacos de lixo, um rasgado |
| objeto | `placa_rua_mercado` | x/y | 63×97 | (33, 81) | 1×1 | 76 | s | P1 | Placa de rua RUA DO MERCADO (PLACAS_CENTRO) |
| objeto | `placa_avenida_central` | x/y | 67×98 | (35, 82) | 1×1 | 76 | s | P1 | Placa de rua AVENIDA CENTRAL (PLACAS_CENTRO) |
| objeto | `placa_rua_pedras` | x/y | 63×97 | (33, 81) | 1×1 | 76 | s | P1 | Placa de rua RUA DAS PEDRAS (PLACAS_CENTRO) |
| objeto | `placa_travessa_correio` | x/y | 83×102 | (43, 86) | 1×1 | 76 | s | P1 | Placa de rua TRAVESSA DO CORREIO (PLACAS_CENTRO) |
| objeto | `placa_praca_relogio` | x/y | 71×99 | (37, 83) | 1×1 | 76 | s | P1 | Placa de rua PRAÇA DO RELÓGIO (PLACAS_CENTRO) |
| objeto | `placa_embarque` | x/y | 96×101 | (16, 53) | 5×1 | 58 | s | P1 | Placa PONTO DE EMBARQUE / ÔNIBUS (onde saíram os ônibus) |
| objeto | `placa_delegacia` | x/y | 96×101 | (16, 53) | 5×1 | 58 | s | P1 | Placa DELEGACIA / AVENIDA CENTRAL (gancho do M10) |
| objeto | `placa_centro` | x/y | 64×85 | (16, 53) | 3×1 | 58 | s | P1 | Placa de entrada CENTRO |
| objeto | `mesa_posta` | - | 96×62 | (48, 14) | 3×3 | 28 | s | P1 | Lareira: mesa posta com toalha, 4 cadeiras, pratos de comida seca |
| objeto | `mesa_posta_b` | x/y | 64×51 | (32, 19) | 2×2 | 28 | s | P1 | Lareira: mesa posta de 2 lugares |
| objeto | `faca_parede` | x/y | 32×59 | (16, 43) | 1×1 | 46 | n | P1 | Lareira: barra magnética na parede da cozinha com a FACA DE COZINHA (item, decisão 74), concha e espátula; vai na célula da parede (elevação 22) |
| objeto | `faca_parede_vazia` | x/y | 32×59 | (16, 43) | 1×1 | 46 | n | P1 | A mesma barra depois de pegar a faca (marca na parede) (elevação 22) |
| objeto | `quadro_cozinha` | x/y | 32×65 | (16, 49) | 1×1 | 52 | n | P1 | Lareira: quadro de cortiça com comandas e o bilhete (documento bilhete_cozinha); vai na célula da parede, ao lado da faca (elevação 32) |
| objeto | `xicaras_balcao` | - | 32×44 | (16, 28) | 1×1 | 32 | n | P1 | Lanchonete: xícaras com café seco, sobre o balcão (elevação 28) |
| objeto | `caderno_balcao` | - | 32×43 | (16, 27) | 1×1 | 30 | n | P1 | Lanchonete: caderno aberto ao lado do caixa (documento caderno_lanchonete), sobre o balcão (elevação 28) |
| objeto | `relogio_parede` | x/y | 32×77 | (16, 61) | 1×1 | 63 | n | P1 | Lanchonete: relógio de parede parado às 4h10 (na parede) (elevação 49) |
| objeto | `forno_padaria` | x/y | 80×95 | (32, 55) | 3×2 | 76 | s | P1 | Padaria: forno de lastro com 2 portas e chaminé até o teto |
| objeto | `prateleira_pao` | x/y | 48×84 | (16, 60) | 2×1 | 62 | s | P1 | Padaria: estante de cestos quase vazia (encostar na parede) |
| objeto | `prateleira_pao_galoes` | x/y | 48×84 | (16, 60) | 2×1 | 62 | s | P1 | Padaria: estante com galões de água no lugar do pão |
| objeto | `vitrine_padaria` | x/y | 48×53 | (16, 29) | 2×1 | 30 | s | P1 | Padaria: balcão-vitrine vazio (farelo) |
| objeto | `mesa_farinha` | - | 64×54 | (32, 22) | 2×2 | 27 | s | P1 | Padaria: mesa de trabalho com farinha, rolo e massa seca |
| objeto | `sacos_farinha` | - | 32×36 | (16, 20) | 1×1 | 23 | s | P1 | Padaria: sacos de farinha empilhados |
| objeto | `gondola_garrafas` | x/y | 64×78 | (16, 46) | 3×1 | 46 | s | P1 | Mercearia: gôndola saqueada, só garrafas de água da torneira (rótulo azul) |
| objeto | `caixote_frutas` | x/y | 48×39 | (16, 15) | 2×1 | 16 | s | P1 | Mercearia: banca de caixotes, frutas podres |
| objeto | `balanca` | - | 32×50 | (16, 34) | 1×1 | 37 | n | P1 | Mercearia: balança de prato sobre o balcão (elevação 28) |
| objeto | `prateleira_ferragens` | x/y | 48×86 | (16, 62) | 2×1 | 64 | s | P1 | Ferragens: estante de aço com tintas, caixas e corda |
| objeto | `prateleira_ferragens_vazia` | x/y | 48×86 | (16, 62) | 2×1 | 64 | s | P1 | Ferragens: estante saqueada |
| objeto | `painel_ferramentas` | x/y | 48×84 | (16, 60) | 2×1 | 62 | n | P1 | Ferragens: painel perfurado com o contorno das ferramentas que levaram (cadeado, corrente); na parede (elevação 18) |
| objeto | `carretel` | - | 32×48 | (16, 32) | 1×1 | 34 | s | P1 | Ferragens: suporte de carretéis vazios (corrente e cabo acabaram) |
| objeto | `latas_tinta` | - | 32×25 | (16, 9) | 1×1 | 14 | n | P2 | Ferragens: latas de tinta empilhadas |
| objeto | `faca_chao` | x/y | 32×16 | (16, 0) | 1×1 | 2 | n | P1 | Faca de cozinha no chão (item; ao longo de L) |
