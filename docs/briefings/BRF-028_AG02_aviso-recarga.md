# BRF-028 — AG02 — T-036 Aviso de recarga automática
**Leia:** `docs/agentes/AG02_ui.md`; `src/ui/game_ui.gd` (trata `dry` e `shot` de `explore_shoot`); `src/match/test_room.gd` (`explore_shoot` agora devolve `&"reload"`); no turno `action_resolved(info)` traz `info.auto_reload`. **Regra:** respostas curtas; sem commit/push/branches. Outro agente trabalha em paralelo; não toque fora do permitido.
**Fazer:** mostrar "RECARREGANDO" (texto em `data/i18n/`) quando `explore_shoot` devolve `&"reload"` e quando `info.auto_reload` vier no turno (linha de resultado do simples e equivalente no clássico). Teste.
**Permitido:** `src/ui/`, `tests/ui/`, `data/i18n/`. **Proibido:** o resto.
**Pronto quando:** `./scripts/test.sh` passa.
**Entrega:** até 3 linhas.
