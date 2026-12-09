# Scripts Lua do Aseprite

## protagonista.lua
Gera o protagonista em 3 vistas, só em 32×48 (decisões 17 e 18), num sprite novo, com paleta própria de 34 cores + transparente (modo indexado; as 3 últimas são da mochila), 4 camadas (`sombra`, `corpo`, `braco_arma`, `braco_lanterna`) e 6 tags, todas com 4 quadros:
- `idle_down` e `walk_down`: frente (não mudou);
- `idle_up` e `walk_up`: costas, com a mochila; a arma fica à direita da tela;
- `idle_side` e `walk_side`: perfil direito (o jogo espelha para a esquerda). A caminhada alterna passo aberto (quadros 1 e 3) e cruzado (2 e 4).

Idle a 260 ms por quadro e walk a 140 ms, iguais nas 3 vistas.

### Como rodar
1. No Aseprite 1.3.x: **Arquivo → Scripts → Abrir pasta de scripts** e copie `protagonista.lua` para lá.
2. **Arquivo → Scripts → Atualizar scripts** e depois **Arquivo → Scripts → protagonista**.
3. O sprite abre como `protagonista_32x48.aseprite` (ainda não salvo). Retoque e salve.

### Como os dados se organizam
- Partes da frente: `shadow`, `leg_l`, `leg_r`, `torso`, `arm_gun`, `arm_light`. As outras vistas usam o prefixo de `VIEWS` (`up_`, `side_`); parte sem versão própria (a sombra) usa a da frente.
- `leg_l` é a perna do lado da arma (no perfil, a perto da câmera).
- No perfil, cada quadro da caminhada troca as pernas pelas poses `side_leg_*_frente`, `_passa` e `_tras` (campo `use` em `ANIMS`).

### Exportar para a Godot (PNG + JSON)
- Pelo menu: **Arquivo → Exportar folha de sprites**. Em *Layout*, escolha *Horizontal Strip*; em *Output*, marque *Output File* (PNG) e *JSON Data* (formato *Array*) e, em *Meta*, *Tags*. Para exportar o braço da arma separado (o GDD 8.2 pede o braço acompanhando a mira), marque *Split Layers* ou esconda as camadas que não quiser antes de exportar.
- Pela linha de comando:
  `aseprite -b protagonista_32x48.aseprite --sheet protagonista_32x48.png --data protagonista_32x48.json --format json-array --sheet-type horizontal --list-tags`

### Arquivos de apoio (Python + Pillow, fora do Aseprite)
- `protagonista_previa.py <protagonista.lua> <pasta> [referência]`: lê os dados do próprio Lua e gera a folha ampliada (×6), GIFs das tags, as 3 vistas lado a lado (`direcoes_*.png/.gif`) e uma comparação com a referência (a folha do dono com frente, costas e perfil).
- `protagonista_rascunho.py <referência> <saída.lua>`: gera o rascunho dos pixels da frente (nos 3 tamanhos antigos) a partir da referência antiga. Os dados em `protagonista.lua` já foram limpos à mão e as costas e o perfil foram desenhados à mão: não cole um rascunho novo sobre eles sem pedido.

## infectado_comum.lua
Gera o infectado comum em 3 vistas, só em 32×48 (decisões 17 e 18), num sprite novo, com paleta própria de 30 cores + transparente (modo indexado; 8 cores iguais às do protagonista, marcadas no script), 3 camadas (`sombra`, `corpo`, `bracos`) e 6 tags, todas com 4 quadros:
- `idle_down` e `walk_down`: frente (não mudou);
- `idle_up` e `walk_up`: costas; braços e sombra são os da frente;
- `idle_side` e `walk_side`: perfil direito (o jogo espelha para a esquerda). A perna de perto dá o passo e a de longe é arrastada.

Idle com balanço lento (340 ms por quadro); walk com passo arrastado, tempos desiguais (220, 160, 300 e 180 ms) e cabeça pendendo, iguais nas 3 vistas. Vermelho só em sangue e olhos.

- **Dados:** como no protagonista: partes da frente sem prefixo (`shadow`, `leg_l`, `leg_r`, `torso`, `head`, `arm_l`, `arm_r`), as outras vistas com o prefixo de `VIEWS` (`up_`, `side_`), parte sem versão própria usa a da frente, e poses da caminhada de perfil trocadas por quadro (campo `use`). No perfil, `leg_l`/`arm_l` são o lado perto da câmera e `arm_r` só tem o que aparece; na camada `corpo`, `leg_r` é desenhada antes de `leg_l` para a perna de perto ficar por cima.

- **Como rodar:** igual ao protagonista (copiar para a pasta de scripts e rodar **Arquivo → Scripts → infectado_comum**). O sprite abre como `infectado_comum_32x48.aseprite` (ainda não salvo).
- **Exportar:** igual ao protagonista, trocando os nomes dos arquivos.
- **Tempo por quadro:** cada quadro pode ter `ms` próprio em `ANIMS`; sem ele, vale o `ms` da animação.
- `infectado_previa.py <infectado_comum.lua> <pasta> [referência] [protagonista.lua]`: folha ampliada (×6), GIFs das tags, as 3 vistas lado a lado (`direcoes.png` e `direcoes_<idle|walk>.gif`), comparação com a referência (a folha do dono com frente, costas e perfil) e prévia lado a lado com o protagonista (×1 e ×6, PNG e GIFs).
- `infectado_rascunho.py <referência> <protagonista.lua> <saída.lua>`: rascunho dos pixels e da paleta a partir da referência. Os dados em `infectado_comum.lua` foram redesenhados e limpos à mão sobre ele: não cole um rascunho novo sobre eles sem pedido.
