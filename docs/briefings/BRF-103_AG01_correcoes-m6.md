# BRF-103 — T-107 (AG01): correções do qa-M6

Leia `docs/qa/qa-M6.md` (K1, K2, K3).

- K1: a fala `infectados_grupo_ver` tem que sair antes de qualquer um do grupo ver o jogador (vindo pela rua, agachado ou não). Ajuste em `group_lines.gd` (distância/condição) ou na visão; se precisar mudar posição ou direção do `comum_1` em `ruas.json`, não mexa: descreva no relatório.
- K2: o save manual na igreja não pode ser sobrescrito pelo autosave ao sair (`campaign.gd:206`). Morrer depois de salvar e CONTINUAR volta ao ponto salvo (o último save, seja manual ou automático, deve ser coerente: defina e documente a regra).
- K3: CONTINUAR de um save feito dentro de uma casa não pode perder itens pegos ali (abrir na entrada do mapa é aceitável, desde que os itens pegos fiquem no inventário e não reapareçam).
- Testes para os três.

Em paralelo: AG07 na T-108 (`data/mundo/casa_*_cima.json`, `scripts/mundo/gerar_casas.py`, `tests/match/test_casas*.gd`). Não mexer nesses. Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
