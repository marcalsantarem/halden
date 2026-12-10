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

`python3 -I scripts/art/iso/gerar_cenario_iso.py [--saida <pasta>] [--paleta <pasta>] [--previa <pasta>]`

- Determinístico (mesma entrada, mesma saída); ~4 s.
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
