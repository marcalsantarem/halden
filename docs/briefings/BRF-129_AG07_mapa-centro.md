# BRF-129 — T-134 (AG07): mapa do centro (M9)

Base: decisões 71–74; textos `data/i18n/centro_pt_BR.json` e `docs/narrativa.md` ("Centro (T-131)"); padrão de `scripts/mundo/gerar_ruas.py` e contrato no topo de `src/match/iso/world_map.gd`.

Fazer:
- `scripts/mundo/gerar_centro.py` → `data/mundo/centro.json` (`"textos": "centro"`), só de dia (decisão 72): Praça do Relógio, Rua do Mercado, Rua das Pedras, Avenida Central (no fim, a delegacia fechada/bloqueada, porta trancada com fala, gancho do M10), Travessa do Correio; placas; carros e ônibus abandonados; barricadas.
- ~15 infectados comuns distribuídos (lentos de dia), com rotas de contorno e espaço para chegar por trás (golpe de surpresa da faca, decisão 74).
- Portas dos 5 estabelecimentos com `destino` para interiores que ainda não existem (T-135): trancadas com fala por enquanto, fáceis de ligar.
- Documentos e falas da T-131 que ficam na rua; atualizar total de documentos e testes.
- Ligação: das ruas do M6 (Bairro Vale Norte) ao centro, por uma saída nova em `gerar_ruas.py`/`ruas.json`, e volta.
- Arte: o AG08 está fazendo as peças do centro em paralelo (T-133, `docs/arte-kit-iso.md`). Use as que existirem ao terminar; onde faltarem, peças atuais, e liste no relatório o que trocar.
- Testes do mapa (como `test_ruas`/`test_posto`). Captura em `docs/arte/m9/`.

Em paralelo: AG08 (scripts/art, assets/tiles, docs/arte-kit-iso.md), AG01 (campanha, igreja, menu). Não mexer nesses. Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
