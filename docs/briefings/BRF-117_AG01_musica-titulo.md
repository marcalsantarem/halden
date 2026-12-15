# BRF-117 — T-121 (AG01): música do título cortada (L1)

Defeito L1 de `docs/qa/qa-M7.md`. Ao sair da partida (pausa → MENU INICIAL ou fim do Ato I), o `MatchAudio._exit_tree` agenda `release_loops_unless` com 0,5 s; quando dispara, o menu já tocou `musica_menu` e o timer chama `set_music("")`, cortando-a. Ver `src/match/match_audio.gd:65-67`, `src/core/audio.gd:135-138`, `src/ui/menu.gd:74`.

Fazer: a música do título continua tocando após sair da partida pelos dois caminhos; os loops da partida (ambiente, tensão) param. Teste que reproduz o defeito e passa com a correção.

Em paralelo: AG07 mexe em `src/ui/touch_controls.gd` e `src/match/test_room.gd`. Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
