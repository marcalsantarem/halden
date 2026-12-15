# BRF-118 — T-122 (AG07): arrasto sobre infectado abre a luta (L2)

Defeito L2 de `docs/qa/qa-M7.md`. No toque, `has_tap_target()` deveria só verificar se há alvo, mas chama `room.explore_aim()`, que já executa `begin_encounter`. Ver `src/ui/touch_controls.gd:163` e `:215`, `src/match/test_room.gd:282-288`.

Fazer: verificar o alvo sem efeito colateral; só um toque curto (≤ 6 px, regra da T-114) sobre o infectado abre a luta; um arrasto vira joystick. Teste que reproduz o defeito e passa com a correção.

Em paralelo: AG01 mexe em `src/match/match_audio.gd`, `src/core/audio.gd` e `src/ui/menu.gd`. Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
