# BRF-108 — T-117 (AG06 + AG04): limpeza

Duas partes independentes, dois agentes.

## AG06 — fala `igreja_ver`
`igreja_ver` ("Tem luz lá dentro.") não aparece mais desde que a porta da igreja virou `porta` (T-098). Decida e aplique uma destas, a mais simples que funcione:
- incluir no início da fala de entrada da igreja em `scripts/mundo/gerar_igreja.py` (linha da entrada `porta`: hoje `igreja_porta+igreja_dentro`) e rodar o gerador; ajustar o teste de `tests/match/test_igreja.gd` se ele checar a fala; ou
- remover a chave de `data/i18n/ruas_pt_BR.json` (e de `scripts/mundo/gerar_ruas.py`, se só a porta antiga usava) e atualizar `docs/narrativa.md`.
Revise também os textos novos da T-104 (`curativo_achado`, `kit_sacristia`) e ajuste se preciso.

## AG04 — "fôlego"
A decisão 39 tirou o fôlego do jogo. Remover ou reescrever todas as menções em `docs/design/combate-turnos.md` (≈14) para refletir as regras atuais (custos de ação, fuga, decisão 55). Conferir `docs/gdd.md` também.

Não mexer em `src/`, `assets/`. Pronto: `./scripts/test.sh` verde (parte AG06). Sem git.
