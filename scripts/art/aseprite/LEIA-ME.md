# Scripts Lua do Aseprite

## protagonista.lua
Gera o protagonista visto de frente (`down`) num sprite novo, com paleta própria de 31 cores + transparente (modo indexado), 4 camadas (`sombra`, `corpo`, `braco_arma`, `braco_lanterna`) e 2 tags: `idle_down` (4 quadros) e `walk_down` (4 quadros).

### Como rodar
1. No Aseprite 1.3.x: **Arquivo → Scripts → Abrir pasta de scripts** e copie `protagonista.lua` para lá.
2. **Arquivo → Scripts → Atualizar scripts** e depois **Arquivo → Scripts → protagonista**.
3. O sprite abre como `protagonista_32x48.aseprite` (ainda não salvo). Retoque e salve.

### Como trocar o tamanho
Edite a linha do topo do script: `local SIZE = "32x48"` (padrão), `"24x32"` ou `"48x64"`. Rode de novo: cada execução cria um sprite novo.

### Exportar para a Godot (PNG + JSON)
- Pelo menu: **Arquivo → Exportar folha de sprites**. Em *Layout*, escolha *Horizontal Strip*; em *Output*, marque *Output File* (PNG) e *JSON Data* (formato *Array*) e, em *Meta*, *Tags*. Para exportar o braço da arma separado (o GDD 8.2 pede o braço acompanhando a mira), marque *Split Layers* ou esconda as camadas que não quiser antes de exportar.
- Pela linha de comando:
  `aseprite -b protagonista_32x48.aseprite --sheet protagonista_32x48.png --data protagonista_32x48.json --format json-array --sheet-type horizontal --list-tags`

### Arquivos de apoio (Python + Pillow, fora do Aseprite)
- `protagonista_previa.py <protagonista.lua> <pasta> [referência]`: lê os dados do próprio Lua e gera folhas ampliadas (×6), GIFs das tags e uma comparação com a referência.
- `protagonista_rascunho.py <referência> <saída.lua>`: gera o rascunho dos pixels a partir da referência. Os dados em `protagonista.lua` já foram limpos à mão: não cole um rascunho novo sobre eles sem pedido.

## infectado_comum.lua
Gera o infectado comum visto de frente (`down`) só em 32×48 (decisões 17 e 18), num sprite novo, com paleta própria de 30 cores + transparente (modo indexado; 8 cores iguais às do protagonista, marcadas no script), 3 camadas (`sombra`, `corpo`, `bracos`) e 2 tags: `idle_down` (4 quadros, balanço lento) e `walk_down` (4 quadros, passo arrastado com tempos desiguais e cabeça pendendo). Vermelho só em sangue e olhos.

- **Como rodar:** igual ao protagonista (copiar para a pasta de scripts e rodar **Arquivo → Scripts → infectado_comum**). O sprite abre como `infectado_comum_32x48.aseprite` (ainda não salvo).
- **Exportar:** igual ao protagonista, trocando os nomes dos arquivos.
- **Tempo por quadro:** cada quadro pode ter `ms` próprio em `ANIMS`; sem ele, vale o `ms` da animação.
- `infectado_previa.py <infectado_comum.lua> <pasta> [referência] [protagonista.lua]`: folha ampliada (×6), GIFs das tags, comparação com a referência e prévia lado a lado com o protagonista (×1 e ×6, PNG e GIFs).
- `infectado_rascunho.py <referência> <protagonista.lua> <saída.lua>`: rascunho dos pixels e da paleta a partir da referência. Os dados em `infectado_comum.lua` foram redesenhados e limpos à mão sobre ele: não cole um rascunho novo sobre eles sem pedido.
