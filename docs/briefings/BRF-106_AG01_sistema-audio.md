# BRF-106 — T-110 (AG01): sistema de áudio

Decisão 62. O AG08 (T-109, em paralelo) gera `assets/audio/*.wav` e o manifesto `assets/audio/sons.json` (contrato em `docs/briefings/BRF-105_AG08_audio-script.md`). Enquanto os arquivos não existem, o sistema tem de funcionar sem som (id ausente = silêncio, sem erro).

Fazer:
- Autoload `Audio` (`src/core/audio.gd`, registrado no `project.godot`): barramentos Master, Efeitos, Ambiente, Música, UI (`default_bus_layout.tres`). API pública (o AG02 usa nas opções, T-111): `Audio.play(id, pos := null)`, `Audio.play_ui(id)`, `Audio.set_ambient(id)`, `Audio.set_music(id)`, `Audio.set_volume(bus: StringName, linear: float)`, `Audio.volume(bus) -> float`. Volumes salvos num arquivo de ajustes `user://ajustes.cfg` (seção `audio`); o AG02 usa o mesmo arquivo para texto e idioma (seção `ui`): crie a função utilitária de ajustes em `src/core/settings.gd` (`Settings.get_value(sec, key, default)`, `Settings.set_value(sec, key, v)`, salva na hora).
- Ligar sons aos eventos: passos por tipo de chão, tiro (posicional), recarga, golpes, dano/morte, infectados (gemido perto, alerta, ataque, morte), portas, itens, documentos, salvar, baú; ambiente por mapa (floresta, vento nas ruas, chuva no prólogo, interior) e música (`musica_tensao` no combate).
- Navegador: áudio só começa após o primeiro toque/clique (regra do browser); trate isso.
- Testes (sem depender dos `.wav`).

Em paralelo: AG08 (`scripts/audio/`, `assets/audio/`), AG02 (`src/ui/`, `data/i18n/ui_pt_BR.json`). Não mexer nesses. Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
