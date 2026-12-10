# BRF-045 — AG02 — T-028 RECAR. no corpo a corpo
**Leia:** `docs/agentes/AG02_ui.md`; decisões 26 e 28. **Regra:** respostas curtas; sem commit/push/branches. Outro agente (AG04) mexe em `docs/gdd.md` em paralelo; não toque.
**Problema:** no combate clássico (padrão), com faca ou pé de cabra equipado o botão RECAR. aparece/fica ativo, mas arma corpo a corpo não tem munição.
**Fazer:** com arma corpo a corpo (ou sem arma), RECAR. some ou fica desativado no combate clássico e no simplificado, no 2D e no iso; testes.
**Permitido:** `src/ui/`, `tests/ui/`, `data/i18n/`.
**Pronto quando:** `./scripts/test.sh` passa; captura 844×390 do turno com pé de cabra em `/tmp/claude-0/s/096661945774/scratchpad/t028/`.
**Entrega:** até 5 linhas.
