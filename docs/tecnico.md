# Técnico — Ashford

## Godot
- **Versão:** Godot **4.7.2-stable** (oficial, `4.7.2.stable.official.ed1daf0bf`), a estável mais recente em 2026-12-09.
- **Instalação:** `scripts/setup_godot.sh` (idempotente; confere SHA-512 do release oficial).
  - Binário: `/opt/godot/Godot_v4.7.2-stable_linux.x86_64`, links `/opt/godot/godot` e `/usr/local/bin/godot`.
  - Templates (só web): `~/.local/share/godot/export_templates/4.7.2.stable/`.
  - Variáveis: `GODOT_VERSION`, `GODOT_INSTALL_DIR`, `GODOT_BIN_LINK` (vazio = sem link), `GODOT_CACHE_DIR`.
- Os scripts acham a Godot por `$GODOT`, depois `godot` no PATH, depois `/opt/godot/godot`.

## Comandos
| Ação | Comando |
|---|---|
| Instalar Godot + templates | `scripts/setup_godot.sh` |
| Testes (sem tela) | `scripts/test.sh` |
| Build web | `scripts/build_web.sh` → `build/web/index.html` |
| Rodar a cena inicial sem tela | `godot --headless --path . --quit-after 30` |

## Projeto
- `project.godot`: nome Ashford; cena inicial `src/core/main.tscn`; renderer **Compatibility** (WebGL 2 / GLES3, roda em web e celular).
- Resolução: 216 px de altura; largura = piso(largura·216/altura), mínimo 320 px, sem máximo; `aspect=keep_height`, `scale_mode=fractional` (decisão 20); filtro `nearest`; snap de pixel. Paisagem (`handheld/orientation=0`).
- Autoload `Display` (`src/core/display.gd`): recalcula a largura interna a cada mudança de janela; a sobra vira faixa preta.
- Pastas: `src/core/`, `src/match/`, `src/systems/`, `src/ui/`, `data/`, `tests/`, `scripts/sim/`.
- Versionar os `*.import` e `*.uid` gerados ao lado dos arquivos; `.godot/` e `build/` ficam fora do Git.

## Testes
- **Runner próprio** (`tests/runner.gd`): sem dependência de addon, roda direto com `--headless -s` e cabe no que o projeto precisa hoje.
- Arquivos `tests/**/test_*.gd` estendem `res://tests/test_case.gd` e definem métodos `test_*()`; asserções: `assert_true`, `assert_false`, `assert_eq`, `assert_not_null`.
- Erros de execução dentro de um teste também contam como falha (Logger do motor). Saída: contagem total, passaram, falharam; código 1 se algo falhar ou se não houver testes.

## Build web e publicação
- Preset `Web` em `export_presets.cfg`: variante **sem threads** (não exige SharedArrayBuffer; funciona no Safari/iOS e em qualquer hospedagem). Compressão de textura para desktop e celular.
- CI: `.github/workflows/web.yml` — em push na `dev` ou na `main`: instala a Godot, roda testes e exporta web. `dev` publica em `dev--halden-game.netlify.app` (alias `dev`); `main` publica em produção, `halden-game.netlify.app` (decisão 19). Sem os secrets, a publicação é pulada com aviso.
- `netlify.toml`: cabeçalhos COOP/COEP (prontos para threads), `no-cache` no `index.html`. Desativar os builds automáticos do Netlify no painel: o build é feito no GitHub Actions.
