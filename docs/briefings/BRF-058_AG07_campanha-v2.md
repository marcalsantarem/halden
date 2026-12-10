# BRF-058 — AG07 — T-067 CAMPANHA v2 com o kit v2
**Leia:** `docs/agentes/AG07_arquiteto.md`; decisões 32, 33, 36, 37; `docs/arte-kit-iso.md` (kit v2, escala nova); `assets/tiles/iso/kit_iso.json`; `src/match/campaign.gd/.tscn`, `src/match/iso/iso_kit.gd`, `world_map.gd`, `iso_tiles.gd`; `data/mundo/prologo.json`; `data/luz.json` (`cenario`). **Prévias-alvo** (montagem do AG08): `/tmp/claude-0/s/096661945774/scratchpad/t066/parada_fachada_x1.png` e `deslizamento_x1.png`. **Regra:** respostas curtas; sem commit/push/branches.
**O que o dono quer (decisão 37):** mapa **maior e cheio de objetos**, prédios e carros grandes perto do personagem, luz como está.
**Fazer:**
(1) Suporte no jogo às camadas novas do kit v2 (`decoracao` — decalques de chão sob os atores; `telhado` — some/fica translúcido quando o jogador está dentro ou atrás do prédio) e às peças maiores (várias células, passarela/escada do motel; o 2º andar pode ser só visual neste marco).
(2) Refazer `data/mundo/prologo.json` no espírito das prévias: estrada com faixa dupla saindo do deslizamento (carros parados, cones, cavalete ESTRADA FECHADA, guard-rail, pinheiros) até a parada — lanchonete com estacionamento, mesas, caçamba, postes com fios; motel de 2 andares com passarela, escada, letreiro, máquina de refrigerante e gelo; grama, arbustos e árvores em volta. Interiores da lanchonete e de um quarto do motel acessíveis. Colisão e navegação coerentes com as peças.
(3) Manter o que o M4 vai usar: ponto de início perto do carro do protagonista no deslizamento, quarto do motel com cama, placa da trilha.
(4) Capturas da CAMPANHA rodando (estrada, parada, interior) em `/tmp/claude-0/s/096661945774/scratchpad/t067/`.
**Permitido:** `src/match/` (campaign e `iso/`), `data/mundo/`, `data/luz.json` (só `cenario`), `tests/`. **Proibido:** `assets/` (pedir ao AG00 se faltar peça), sala de teste além do necessário, combate.
**Pronto quando:** CAMPANHA abre pelo menu, anda-se da estrada ao quarto sem atravessar paredes; desempenho ok no navegador (sem queda visível); `./scripts/test.sh` passa.
**Entrega:** até 5 linhas.
