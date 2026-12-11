# BRF-092 — T-095 (AG08): interiores das casas e da igreja

Base: decisões 44, 56, 58; `docs/narrativa.md` seção "Casas das primeiras ruas" (moradores e traços); kit e convenções em `scripts/art/iso/gerar_cenario_iso.py` / `docs/arte-kit-iso.md` (veja os interiores do M4/M5: lanchonete, motel, loja).

Fazer (por script, determinístico):
- Peças de interior para 7 casas com arquitetura interna distinta (pisos, paredes, rodapés, escadas nos sobrados, portas internas) e mobília que conte quem morava: quarto de meninos (aldin), sala de idoso com galões (holm), casa barricada com quarto da avó acamada (varga), caixas de mudança e berço (fenwick), cadernos e plantas (quill), farda e coisas de policial (dunn), filtro caseiro e cartas (strand). Cozinhas, banheiros, salas e quartos com variedade.
- Igreja por dentro: nave, bancos, altar, velas, cobertores, garrafas de água lacrada, sacristia, baú (para a T-101).
- Atualizar `docs/arte-kit-iso.md`. Prévias em `docs/arte/m6/`.

Em paralelo: AG07 na T-096 (mapa das ruas: `data/mundo/`, `scripts/mundo/`). Não mexer nesses, nem em código ou textos. Pronto: kit regenerado, `--import` ok, `./scripts/test.sh` verde. Sem git.
