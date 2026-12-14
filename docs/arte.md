# Arte do Ashford

Guia de arte para o dono. Direção de arte: `docs/gdd.md` seção 8. Tiles e objetos iso: `docs/arte-kit-iso.md` (T-051).

## Isométrico

Guia dos personagens iso (T-049, T-050, T-053, decisões 18, 32, 33 e 35). A arte sai pronta do script (decisão 35): o dono não desenha, só roda o modelo no Aseprite e exporta (seções 9 e 10). Itens marcados **[PROPOSTA]** aguardam aprovação do dono; o resto descreve o que o jogo já usa.

### 1. Projeção

- Isométrica 2:1. 1 px do mundo em X vira (1, 0,5) na tela; em Y, (−1, 0,5) (`IsoMath`).
- Uma casa de 16 px do mundo (grade do protótipo) vira um losango de **32 × 16 px** na tela. O tamanho final do tile é proposto na T-051.
- Linhas do chão: 2 px na horizontal para 1 px na vertical, sem degraus irregulares.
- Os personagens são vistos como se a câmera estivesse elevada 30° acima do chão. Assim, uma diagonal do chão fica com a inclinação 2:1 do losango.

### 2. Tamanho do personagem

- Personagem com **32 × 48 px** (decisão 18): do pé ao topo da cabeça são cerca de 45 px, e o corpo tem de 14 a 18 px de largura.
- **Quadro de 48 × 48, com o pé em (24, 46)** (decisão 33). O personagem continua com 32 × 48, centrado; os 8 px a mais de cada lado são para braços estendidos, golpe e morte deitada.
- O jogo lê o pé no slice `pe` do JSON (seção 6), não numa constante.
- O 2D continua com 32 × 48 e não muda.

### 3. Direções

São 5 direções desenhadas e 3 espelhadas pelo jogo (`flip_h`):

| Tag | Personagem olha para | Espelho no jogo |
|---|---|---|
| `s` | a câmera (de frente) | — |
| `se` | baixo e direita da tela (diagonal 2:1) | `sw` |
| `e` | a direita da tela (perfil direito) | `w` |
| `ne` | cima e direita da tela (diagonal 2:1, 3/4 de costas) | `nw` |
| `n` | longe da câmera (de costas) | — |

- No espelho, tudo troca de lado: a lanterna, a alça, o sangue e o cabelo. Mantenha as assimetrias pequenas. A troca de mão da lanterna foi aceita na T-046.

### 4. Animações e quadros [PROPOSTA B]

Todas as animações abaixo já estão desenhadas por script (T-053), nas 5 direções, e gravadas em `assets/sprites/iso/`. Em "Repete", "1×" quer dizer que a animação toca uma vez e para no último quadro.

**Protagonista** (34 quadros por direção; 170 no total):

| Tag | Quadros | ms por quadro | Repete | Uso | Prioridade |
|---|---|---|---|---|---|
| `idle` | 4 | 260 | sim | parado | já existe |
| `walk` | 4 | 140 | sim | andar (72 px/s) | já existe |
| `run` | 4 | 100 | sim | correr (114 px/s) | M3 |
| `aim` | 1 | 200 | sim | mirando a pistola | M3 |
| `shoot` | 2 | 60, 140 | 1× | tiro (recuo; o clarão é luz do jogo) | M3 |
| `reload` | 4 | 150 | 1× | recarga | M4 |
| `melee` | 4 | 120, 80, 80, 200 | 1× | pé de cabra: prepara, golpe, impacto, volta | M3 |
| `push` | 3 | 120, 100, 200 | 1× | empurrão | M3 |
| `use` | 2 | 150, 250 | 1× | interagir, pegar item, curar | M4 |
| `hit` | 2 | 80, 160 | 1× | levar dano | M3 |
| `death` | 4 | 120, 120, 160, 1000 | 1× | morrer (hoje o jogo só tomba o sprite) | M4 |

**Infectado comum** (25 quadros por direção; 125 no total):

| Tag | Quadros | ms por quadro | Repete | Uso | Prioridade |
|---|---|---|---|---|---|
| `idle` | 4 | 340 | sim | vagando parado | já existe |
| `walk` | 4 | 220, 160, 300, 180 | sim | passo arrastado | já existe |
| `alert` | 2 | 200, 400 | 1× | percebe o jogador (cabeça ergue) | M3 |
| `attack` | 4 | 300, 120, 120, 250 | 1× | bote, lento no começo | M3 |
| `grab` | 2 | 250 | sim | segurando o jogador (agarrão) | M3 |
| `hit` | 2 | 80, 200 | 1× | levar dano | M3 |
| `stun` | 3 | 150, 250, 300 | 1× | empurrado ou atordoado: cambaleia | M3 |
| `death` | 4 | 150, 150, 200, 1000 | 1× | cair | M4 |

- Os tempos de idle e walk são os da T-046 e do 2D. Os outros são sugestão: para mudar, peça ao AG08 (vêm de `gerar_iso.py`).
- Itens: lanterna sempre na mão; pistola em `aim`, `shoot` e `reload`; pé de cabra em `melee`. Na morte, o corpo fica deitado na diagonal da tela, dentro do quadro.
- Armas do Ato II em diante (faca, rifle) e o infectado agachado ficam para depois, com tags próprias (ex.: `aim_rifle`).

### 5. Nomes de tags

- O formato é `<anim>_<dir>`: minúsculas, nome da animação em inglês, direção entre `s`, `se`, `e`, `ne` e `n`. Exemplos: `walk_se`, `death_n`.
- O jogo monta o nome assim (`SpriteSheet.iso_anim_for`). Tag com outro nome não toca.
- As animações que tocam uma vez levam **Repetir = 1** na tag (Aseprite 1.3, Propriedades da tag), e o JSON sai com `"repeat": "1"`. O jogo toca essas tags uma vez e para no último quadro; as outras repetem.
- A ordem dos quadros na folha não importa: o jogo lê as tags.

### 6. Ponto do pé (âncora)

- O pé fica em **(24, 46)** no quadro de 48 × 48.
  - É o canto entre os pixels 23/24 e 45/46, o centro da sombra e o ponto de colisão no mundo.
- O ponto do pé é o centro da pegada, não a ponta da bota: na T-046, as botas apoiadas vão da linha 44 à 47, e a borda de baixo corta o contorno da sola. Não mova o personagem dentro do quadro entre direções.
- Nos modelos, o pé tem marca 2 × 2 magenta na camada `_guia`.
  - Também é o slice `pe`, com pivô no pé, que sai no JSON em `meta.slices`. O jogo usa esse pivô (`SpriteSheet.foot_of`); sem o slice, usa o centro da borda de baixo do quadro (24, 48).
- A grade do Aseprite (16 × 8) passa pelo pé, e os vértices do losango caem nos cruzamentos. Ligue a grade em Exibir → Grade.

### 7. Paleta

- Cada personagem tem sua paleta, tirada das rampas do 2D: o protagonista tem 34 cores e o infectado, 30.
  - Há cores em comum (contorno, cabelo, botas).
  - Os modelos vêm em modo indexado, com a paleta pronta e rotulada.
- O contorno é `1a1814`.
- O vermelho fica só para o sangue (`4a1a17`, `6e2520`, `963528`) e para os olhos dos infectados (`a3201a`, `ef4a3a`).
  - O jogo procura essas duas cores dos olhos para fazê-los brilhar (`Infected.EYE_COLORS`). Não troque sem avisar.
- As 3 últimas cores da paleta (ciano, magenta e amarelo) são só da guia. Não use na arte.
- Cenários: cerca de 32 cores por região (GDD 8.2), na T-051.

### 8. Luz e sombra

- A luz vem do alto, da esquerda e um pouco da frente (do lado da câmera).
  - Ficam claras as faces viradas para a esquerda e para a câmera; o lado direito e as costas ficam escuros.
  - Use as rampas de 3 a 5 tons de cada material, sem cor nova.
- Há contorno externo de 1 px em `1a1814`. As bordas internas, onde uma parte passa na frente de outra, ficam escurecidas com a mesma cor.
- **Sem sombra no sprite** (decisão 33). O jogo desenha a sombra: elipse de 14 × 6 px em `1a1814` quase opaca, centrada no pé, sob o corpo (`IsoActorView`). Não desenhe sombra no chão.
- A escuridão, a lanterna e os normal maps (Laigter) são do jogo (GDD 8.4): o sprite fica com a luz neutra acima.

### 9. Modelos de partida (Aseprite)

- **Arquivos:** `art-source/iso/protagonista_iso.lua` e `art-source/iso/infectado_comum_iso.lua`. São gerados por `scripts/art/iso/gerar_iso.py` (com `gerar_modelos_iso.py`), junto com a folha do jogo.
- **Rodar:**
  1. No Aseprite 1.3.x, abra Arquivo → Scripts → Abrir pasta de scripts e copie os `.lua` para lá.
  2. Clique em Atualizar scripts e rode `protagonista_iso` ou `infectado_comum_iso`.
  3. O sprite abre sem salvar, como `protagonista_iso_48x48.aseprite`. Salve em `art-source/iso/` com esse nome.
- **Conteúdo:**
  - Quadro 48 × 48, pé em (24, 46), camadas `_guia` e `corpo` (sem camada de sombra).
    - `_guia` é travada e semitransparente: tem o losango do chão, o pé e marcas de altura a cada 8 px.
  - Todas as tags da seção 4, já desenhadas, na ordem `s`, `se`, `e`, `ne`, `n`, com os tempos por quadro e Repetir = 1 nas que tocam uma vez (tags cinza).
  - O slice `pe` e a grade 16 × 8 alinhada ao pé.
- **Quadros:** a arte final, pixel a pixel igual à folha que o jogo já usa. Não há nada para desenhar.
- O script só cria sprite novo. Nunca altera um `.aseprite` salvo.

### 10. Exportar para o jogo

**Passo a passo (troca automática):** a folha já está em `assets/sprites/iso/`; exportar dá o mesmo resultado (pixels, paleta e JSON).
1. Abra o `.aseprite` salvo em `art-source/iso/` (ex.: `protagonista_iso_48x48.aseprite`), criado pelo modelo da seção 9.
2. Rode Arquivo → Scripts → `exportar_iso` e confirme.
3. Ele grava `assets/sprites/iso/protagonista_iso_48x48.png` e `.json`.
4. Abra o jogo no modo isométrico: a arte nova já aparece, sem mudar código. Rode `./scripts/test.sh` para conferir as tags.

- **O script** (`scripts/art/iso/exportar_iso.lua`): recusa quadro que não seja 48 × 48; esconde as camadas que começam com `_`; exporta a folha em grade de 16 colunas (por linhas) no formato *Array*, com tags e slices; deixa `meta.image` só com o nome do PNG; mostra as camadas de novo. Fora de `art-source/iso/`, grava ao lado do `.aseprite`.
- **Pelo menu:**
  1. Abra Arquivo → Exportar folha de sprites.
  2. Em *Layout*, escolha *By Rows* com 16 colunas (*Constraints*: *Fixed # of Columns* = 16).
  3. Em *Sprite*, escolha camadas visíveis (esconda `_guia`) e todos os quadros.
  4. Em *Borders*, deixe tudo em 0 e sem *Trim*.
  5. Em *Output*, gere PNG e *JSON Data* no formato *Array*, com *Tags* e *Slices* marcados em *Meta*.
- **Pela linha de comando** (`--ignore-layer` vem antes do arquivo):
  `aseprite -b --ignore-layer _guia protagonista_iso_48x48.aseprite --sheet protagonista_iso_48x48.png --data protagonista_iso_48x48.json --format json-array --sheet-type rows --sheet-columns 16 --list-tags --list-slices`
- **Nomes que o jogo lê** (`SpriteSheet`): `assets/sprites/iso/protagonista_iso_48x48.json` e `infectado_comum_iso_48x48.json`, com o PNG na mesma pasta (o jogo usa só o nome do arquivo de `meta.image`).
  - As tags novas só tocam quando o jogo passar a usá-las; hoje toca `idle` e `walk`.
- Folha em grade de 16 colunas (T-090): nenhum lado passa de 8 192 px (limite de textura do WebGL). Hoje: protagonista 768 × 528, infectado 768 × 384, ferido 768 × 576. O teste `test_sprite_sheets_fit_webgl` confere.

### 11. Perguntas ao dono

1. ~~Quadro~~: 48 × 48 (decisão 33).
2. A lista de animações e os quadros da seção 4 (proposta B) estão bons? O que corta ou adia?
3. ~~Sombra~~: do jogo (decisão 33).
4. A lanterna trocando de mão no espelho continua aceita na arte final?

## Áudio (T-109, decisão 62)

Todo o áudio é sintetizado por script, como a arte: sem baixar nada, determinístico (semente fixa por som; mesma entrada, mesma saída). Clima: horror contido, cidade pequena abandonada; música discreta.

- **Gerar:** `python3 -I scripts/audio/gerar_sons.py` (Python + numpy) → `assets/audio/<id>.wav` e `assets/audio/sons.json`. Depois, `godot --headless --path . --import`.
- **Formato:** WAV PCM 16-bit, mono, 22 050 Hz (importado pela Godot como QOA). Total ≈ 5,4 MB em 40 arquivos.
- **Loops:** o WAV leva um bloco `smpl` (loop de 0 ao fim); a Godot detecta na importação (`loop_mode` = *Detect From WAV*), então `AudioStreamWAV.loop_mode` já vem `LOOP_FORWARD`. A cauda de cada loop é dobrada sobre o começo (ou fade cruzado), sem estalo na emenda.
- **Manifesto** (`sons.json`, contrato com o jogo):
  `{"<id>": {"arquivo": "res://assets/audio/<id>.wav", "barramento": "efeitos|ambiente|musica|ui", "volume_db": n, "loop": bool, "variacoes"?: [...]}}`
  - `variacoes` (só nos passos): lista com todos os arquivos, o 1º é o próprio `arquivo` (`<id>.wav`, `<id>_2.wav`, `<id>_3.wav`); o jogo sorteia um.
  - `volume_db` é o volume de partida no jogo (os arquivos saem normalizados em pico; o ajuste fino é por aqui).
- **Ids:**

| Grupo | Ids | Loop |
|---|---|---|
| Jogador | `passo_terra`, `passo_asfalto`, `passo_madeira` (3 variações cada), `respirar_ferido`, `dano_jogador`, `morte_jogador` | `respirar_ferido` |
| Armas | `tiro_pistola`, `recarga_pistola`, `pistola_vazia`, `golpe_pe_de_cabra`, `empurrao` | — |
| Infectados | `infectado_gemido`, `infectado_alerta`, `infectado_ataque`, `infectado_dano`, `infectado_morte`, `ferido_fala` | `infectado_gemido` (3 s) |
| Mundo | `porta_abrir`, `porta_trancada`, `forcar`, `item_pegar`, `documento_abrir`, `salvar`, `bau` | — |
| UI | `ui_mover`, `ui_confirmar`, `ui_voltar` | — |
| Ambiente | `amb_floresta` (14 s), `amb_vento` (12 s), `amb_chuva`, `amb_noite`, `amb_interior` (10 s) | todos |
| Música | `musica_menu` (24 s, ré menor, pad + piano esparso), `musica_tensao` (16 s, drone dissonante + pulso de coração) | todas |

- **Teste:** `tests/audio/test_audio_assets.gd` confere ids mínimos, campos do manifesto, arquivos existentes e importados, loop do import igual ao do manifesto, mono 16-bit, duração por barramento (efeitos ≤ 4 s, ui ≤ 0,5 s, ambiente 6–30 s, música 12–90 s), pico sem clipar e nível mínimo.
- **Trocar um som:** mude a função do id em `gerar_sons.py` (ou grave um WAV por cima, com o mesmo nome) e rode de novo; WAV feito à mão pelo dono deve sair do `CATALOGO` para não ser sobrescrito.
