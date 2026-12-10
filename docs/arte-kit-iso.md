# Kit de tiles iso: estrada, lanchonete e motel (T-051)

Peças do primeiro cenário isométrico (GDD 8.3, decisão 32), com provisórios gerados por código até a arte final do dono no Aseprite. Gerador: `scripts/art/iso/gerar_tiles_iso.py`. Saída: `assets/tiles/iso/` (um PNG por peça + `kit_iso.json`). Paleta para o Aseprite: `art-source/iso/tiles/paleta_estrada_lanchonete_motel.gpl`.

## 1. Proposta de tamanho (para aprovação do dono)

| Item | Proposta | Motivo |
|---|---|---|
| Tile do chão | **32 × 16 px** (losango 2:1) = 1 célula de 16 px do mundo | É a grade do protótipo (`iso_floor.gd`, `iso_walls.gd`): nada muda no código. Personagem 32×48 ocupa ~1 célula de largura (como no Project Zomboid). Escala: 1 célula ≈ 0,8 m |
| Parede | Bloco de 1 célula, **altura 64 px**, **espessura 4 px do mundo**, na borda de trás da célula | 64 px ≈ 2,6 m com o personagem de 48 px (≈ 1,75 m). Parede fina na borda deixa porta e janela no lugar certo e quartos sem "paredão" de 1 célula |
| Vão da porta | 52 px de altura, 1 célula de largura | Cabe o personagem de 48 px |
| Objetos | Múltiplos de célula (ex.: carro 6×2, cama 3×2) | Colisão e ordenação pela mesma grade |

Alternativa (não recomendada): tile 64 × 32 (célula de 32 px). Dobra o detalhe do chão, mas muda a grade do protótipo e deixa o personagem com metade do tile.

## 2. Convenções

- **Projeção:** a de `IsoMath` — mundo (x, y) → tela (x − y, (x + y) / 2); altura z sobe z px.
- **Âncora:** pixel da imagem onde cai o canto (0, 0) do mundo da área da peça (vértice de cima do losango da 1ª célula). No jogo: `position = IsoMath.to_screen(origem)`, `offset = -âncora`.
- **Orientação:** sufixo `_x` = comprimento ao longo do x do mundo (desce para a direita na tela); `_y` = girada (desce para a esquerda). Peças simétricas não têm sufixo.
- **Paredes:** `_x` fica na borda de cima da célula (y = 0) e mostra a face +y; `_y` fica na borda esquerda (x = 0) e mostra a face +x. **Frente** (`_ext`) = face de fora (fachada vista da rua); **fundo** (`_int`) = face de dentro (paredes de trás e divisórias). O **canto** fecha o encontro externo de frente + lateral (célula logo após o fim das duas).
- **Camadas** (GDD 8.3): `chao`, `parede`, `objeto`, `sobreposicao` (letreiros). Ordem pela profundidade do centro de `caixa_mundo` (x + y); itens com `sobre: balcao` vão logo depois do balcão da mesma célula.
- **Luz:** do alto à esquerda; tampa e face esquerda no tom da rampa, face direita um tom abaixo. Sem sombra projetada (a luz é do jogo).
- **Paleta:** 32 cores, 28 delas já usadas nos personagens (tons base compartilhados); novas: 3 âmbares (sódio, faixa amarela, néon) e um branco sujo. **Sem vermelho** (só sangue e olhos).
- **Manifesto** `kit_iso.json`: por peça, `arquivo`, `tamanho`, `ancora`, `celulas` (já giradas no `_y`), `altura`, `caixa_mundo` (x0, y0, x1, y1 do conteúdo, relativo à âncora), `camada`, `prioridade`, `solido`, `provisorio`.

## 3. Lista de peças

P1 = o M4 (prólogo) precisa para ficar jogável; P2 = ambientação; P3 = depois (não gerado). Tamanhos em px; células e âncora da versão `_x` (a `_y` tem células trocadas).

| Grupo | Peça | Or. | Tamanho | Âncora | Células | Altura | Prior. | Descrição |
|---|---|---|---|---|---|---|---|---|
| chão | `chao_asfalto_a` | - | 32×16 | (16, 0) | 1×1 | 0 | P1 | Asfalto molhado |
| chão | `chao_asfalto_b` | - | 32×16 | (16, 0) | 1×1 | 0 | P1 | Asfalto com rachadura e óleo |
| chão | `chao_asfalto_faixa` | x/y | 32×16 | (16, 0) | 1×1 | 0 | P1 | Faixa central amarela tracejada |
| chão | `chao_asfalto_borda` | x/y | 32×16 | (16, 0) | 1×1 | 0 | P1 | Linha branca contínua (borda) |
| chão | `chao_asfalto_vaga` | x/y | 32×16 | (16, 0) | 1×1 | 0 | P2 | Linha de vaga do estacionamento |
| chão | `chao_calcada` | - | 32×16 | (16, 0) | 1×1 | 0 | P1 | Calçada de placas de concreto |
| chão | `chao_terra` | - | 32×16 | (16, 0) | 1×1 | 0 | P1 | Terra e lama |
| chão | `chao_grama` | - | 32×16 | (16, 0) | 1×1 | 0 | P1 | Grama baixa e molhada |
| chão | `chao_cascalho` | - | 32×16 | (16, 0) | 1×1 | 0 | P2 | Cascalho (acostamento, fundos) |
| chão | `chao_lanchonete` | - | 32×16 | (16, 0) | 1×1 | 0 | P1 | Piso xadrez da lanchonete |
| chão | `chao_motel_carpete` | - | 32×16 | (16, 0) | 1×1 | 0 | P1 | Carpete do quarto do motel |
| parede | `parede_lanchonete_ext_{lisa,porta,janela}` | x/y | 32×80 | (16, 64) | 1×1 | 64 | P1 | Fachada: tijolo embaixo, painel verde-azulado, faixa âmbar; porta de vidro; janelão |
| parede | `canto_lanchonete_ext` | - | 32×80 | (16, 64) | 1×1 | 64 | P1 | Pilar de canto externo |
| parede | `parede_lanchonete_int_{lisa,porta,janela}` | x/y | 32×80 | (16, 64) | 1×1 | 64 | P1 | Interior: azulejo até meia altura; porta da cozinha com visor |
| parede | `parede_motel_ext_{lisa,porta,janela}` | x/y | 32×80 | (16, 64) | 1×1 | 64 | P1 | Fachada de tábuas; porta do quarto com número; janela com cortina |
| parede | `canto_motel_ext` | - | 32×80 | (16, 64) | 1×1 | 64 | P1 | Pilar de canto externo |
| parede | `parede_motel_int_{lisa,porta,janela}` | x/y | 32×80 | (16, 64) | 1×1 | 64 | P1 | Interior: papel de parede listrado com mofo, rodapé |
| objeto | `carro_a` | x/y | 128×94 | (32, 30) | 6×2 | 30 | P1 | Sedã abandonado (azul-acinzentado) |
| objeto | `carro_b` | x/y | 128×94 | (32, 30) | 6×2 | 30 | P1 | Perua abandonada (bege), a da lanterna |
| objeto | `deslizamento_a` | - | 64×62 | (32, 30) | 2×2 | 30 | P1 | Monte de terra e pedras (repetir para bloquear a estrada) |
| objeto | `deslizamento_b` | - | 64×62 | (32, 30) | 2×2 | 30 | P1 | Monte de terra com tronco caído |
| objeto | `balcao` | x/y | 32×39 | (16, 23) | 1×1 | 23 | P1 | Balcão da lanchonete (módulo repetível) |
| objeto | `banquinho` | - | 32×30 | (16, 14) | 1×1 | 14 | P1 | Banquinho giratório |
| objeto | `mesa` | - | 32×35 | (16, 19) | 1×1 | 19 | P1 | Mesa com prato pela metade e xícara |
| objeto | `caixa_registradora` | - | 32×50 | (16, 34) | 1×1 | 34 | P1 | Caixa com gaveta aberta (sobre o balcão, z 23) |
| objeto | `telefone` | - | 32×44 | (16, 28) | 1×1 | 28 | P1 | Telefone mudo (sobre o balcão, z 23) |
| objeto | `cama` | x/y | 80×64 | (32, 24) | 3×2 | 24 | P1 | Cama do motel (salvar) |
| objeto | `poste` | - | 32×116 | (16, 100) | 1×1 | 100 | P1 | Poste com luz de sódio (ponto de luz) |
| objeto | `criado_mudo` | - | 32×32 | (16, 16) | 1×1 | 16 | P2 | Criado-mudo |
| objeto | `lixeira` | - | 32×30 | (16, 14) | 1×1 | 14 | P2 | Lixeira de metal |
| sobrep. | `placa_lanchonete` | x/y | 64×96 | (16, 64) | 3×1 | 64 | P2 | Letreiro em dois postes (texto abstrato) |
| sobrep. | `placa_motel` | - | 32×108 | (16, 92) | 1×1 | 92 | P2 | Letreiro vertical do motel |
| objeto | `placa_trilha` | - | 32×40 | (16, 24) | 1×1 | 24 | P2 | Placa da trilha de serviço (roteiro 7.2) |

**P3 (só listados, não gerados):** porta aberta e janela quebrada; telhado/beiral (some quando o jogador entra); meio-fio; box de sofá da lanchonete; pia, fogão e geladeira da cozinha; banheiro do motel (piso, pia, vaso); TV; guarda-corpo e cavaletes de bloqueio; caçamba; decoração do chão (sangue, poças, lixo); bomba de gasolina (só se a lanchonete tiver posto; o posto do roteiro é do Ato I).

## 4. Como rodar

`python3 -I scripts/art/iso/gerar_tiles_iso.py [--saida <pasta>] [--paleta <pasta>] [--previa <pasta>]`

- Determinístico (mesma entrada, mesma saída); roda em menos de 1 s.
- `--previa`: montagem da estrada com as fachadas (`montagem_fachada`), a mesma sem as paredes da frente (`montagem_corte`), ambas ×1 e ×3, e a folha com todas as peças (`folha_pecas_x2.png`). O protagonista iso entra na montagem para escala.
- Os PNG de `assets/tiles/iso/` são **provisórios** e são sobrescritos ao rodar de novo. A arte do dono não vai para essa pasta: fica em `art-source/iso/tiles/` e a troca é da esteira (T-050).
- Para mudar uma peça: funções `*_boxes` (objetos, caixas em px do mundo: L comprimento, A largura, z altura) e `floor_*`/`wall_*` (texturas por coordenada), em `catalog()`.
