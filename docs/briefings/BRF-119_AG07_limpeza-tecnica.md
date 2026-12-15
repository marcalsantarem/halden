# BRF-119 — T-124 (AG07): limpeza técnica

Decisão 67.

Fazer:
- `data/combate_ato1.json`: `supply_act1.weapons.pistol` diz "station", mas a pistola vem da viatura (decisão 52). Corrigir o dado e o teste que o confere (`tests/match/test_turn_controller.gd`) e qualquer uso.
- Aviso "ObjectDB instances were leaked" ao fim de `./scripts/test.sh`: achar a origem e eliminar (nós/recursos não liberados nos testes ou no código). Se vier do próprio motor e não houver correção, documentar em `docs/tecnico.md`.

Em paralelo: AG08 (capturas e GIF, `docs/divulgacao/`), AG06 (textos da página, `docs/divulgacao/`). Pronto: `--import` ok, `./scripts/test.sh` verde e sem o aviso. Sem git.
