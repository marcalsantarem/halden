# BRF-113 — T-116 (AG08): animação de agachar

Decisão 62 (pendência da T-100). Hoje agachar (C / botão AGACHAR) não tem animação própria.

Fazer:
- Quadros de agachado (parado e andando, 8 direções, mesmo estilo e grade de 16 colunas das folhas atuais, limite 8192 px) gerados pelo mesmo pipeline do jogador.
- Ligar no `src/match/player.gd` (só a troca de animação quando agachado).
- Teste da troca. Prévia em `docs/arte/m7/t116_*`.

Em paralelo: AG07 (desempenho/toque), AG04 (constantes), AG02, AG06. Mexa só em assets do jogador, no seu gerador e no trecho de animação do `player.gd`. Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
