# BRF-040 — AG07 — T-045 Sala de teste isométrica (base técnica)
**Leia:** `docs/agentes/AG07_arquiteto.md`; decisão 30; `src/core/main.tscn`; `src/match/test_room.gd/.tscn`, `walls.gd`, `floor.gd`, `nav_grid.gd`, `perception.gd`, `camera_config.gd`, `light_*.gd`, `rain.gd`; `src/ui/game_ui.gd` (API que a UI usa da sala). **Regra:** respostas curtas; sem commit/push/branches. Outros agentes trabalham em paralelo; não toque fora do permitido. Se precisar de algo fora, descreva no relatório.
**Objetivo:** a mesma sala de teste, jogável em isométrico (estilo Project Zomboid, pixel art), para o dono comparar com o 2D.
**Abordagem recomendada (justifique se mudar):** a lógica continua em coordenadas "de mundo" (as mesmas do 2D: colisão, navegação, linha de visão, distâncias de combate de 180 px não mudam); a sala iso **estende** `test_room.gd` e só muda a apresentação com uma projeção iso 2:1 (`src/match/iso/iso_math.gd`: mundo↔tela). Assim a `GameUi` funciona igual (mesma API) e o 2D não muda.
**Fazer:**
(1) `src/match/iso/test_room_iso.tscn/.gd`: mesmo layout da sala 2D; chão em losangos e paredes em blocos iso (dois sentidos) **gerados por código** (texturas desenhadas em `Image` ou `_draw`), cores próximas do 2D; ordenação por profundidade (Y-sort na tela); paredes que ficam entre a câmera e o jogador ficam semitransparentes.
(2) `src/core/main_iso.tscn`: sala iso + a mesma `GameUi` (`room_path`).
(3) Câmera seguindo o jogador projetado (mesmo zoom de `data/camera.json`, enquadramento do encontro da T-040 projetado); chuva ok.
(4) Luz: escuridão, penumbra e lanterna projetadas corretamente (cone na direção do olhar projetada; sombras das paredes iso ou desligadas se custoso — diga qual).
(5) Pontos de extensão para o AG01 (T-048, depois de você): como o jogador/infectados são desenhados na tela (nó visual separado do corpo lógico) e hook de direção em 8 sentidos; input: deixe um ponto único de conversão do vetor de entrada (o AG01 decide o mapeamento).
(6) Testes: `iso_math` ida e volta, ordenação, cena iso carrega e expõe a mesma API da sala 2D.
**Permitido:** `src/match/iso/`, `src/core/main_iso.tscn`, `tests/match/test_iso*.gd`, e em `src/match/` só ganchos mínimos (ex.: tornar métodos sobrescrevíveis) sem mudar o 2D. **Proibido:** `src/ui/`, `assets/`, `scripts/art/`, `project.godot`, `data/`.
**Pronto quando:** `./scripts/test.sh` passa; capturas 844×390 da sala iso (exploração com lanterna, parede semitransparente) em `/tmp/claude-0/s/096661945774/scratchpad/t045/`.
**Entrega:** até 6 linhas, com os pontos de extensão para o AG01.
