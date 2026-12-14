# BRF-093 — T-096 (AG07): mapa das ruas

Base: decisões 44, 52, 56, 57, 58; textos `data/i18n/ruas_pt_BR.json` e `docs/narrativa.md`; kit da T-094 (`docs/arte-kit-iso.md` seção 10, prévias em `docs/arte/m6/`); contrato de pistola e inimigo `comum` (T-099) no topo de `src/match/iso/world_map.gd`. Siga o padrão de `scripts/mundo/gerar_posto.py` (gerador determinístico).

Fazer:
- `scripts/mundo/gerar_ruas.py` → `data/mundo/ruas.json` (`"textos": "ruas"`): Bairro Vale Norte, 5 quadras, 7 casas com pátios distintos (traços de cada família), ruas com nomes e placas, carros abandonados, barricadas.
- Ligação: a saída dos fundos do posto (hoje fim provisório) leva às ruas; tirar o fim provisório do M5 de lá.
- Viatura (Unidade 4) com a pistola (`carro_policia_aberto`, padrão de 7 balas, falas da T-093) antes do primeiro grupo de infectados.
- ~10 infectados comuns distribuídos (vagando/parados), com caminhos que permitam contornar.
- Portas das 7 casas e da igreja com `destino` para interiores que ainda não existem (T-097/T-098): deixe as portas trancadas com fala (`casa_*`) por enquanto, de forma fácil de ligar depois.
- Documentos da T-093 que ficam na rua (aviso_bairro, prancheta_viatura etc.); atualizar total de documentos e testes.
- Luz de fim de tarde (17h–19h).
- Testes do mapa (como `test_posto.gd`).

Em paralelo: AG08 na T-095 (scripts/art, assets/tiles, docs/arte-kit-iso.md). Não mexer nesses. Pronto: `--import` ok, `./scripts/test.sh` verde, captura do mapa em `docs/arte/m6/`. Sem git.
