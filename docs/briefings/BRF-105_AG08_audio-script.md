# BRF-105 — T-109 (AG08): áudio gerado por script

Decisão 62: todo o áudio é sintetizado por script (Python, determinístico, sem baixar nada), como a arte. Clima: horror contido, cidade pequena abandonada.

Fazer:
- `scripts/audio/gerar_sons.py` → `assets/audio/` em `.wav` (16-bit, 22050 ou 44100 Hz, mono para efeitos), com comando no topo.
- Manifesto `assets/audio/sons.json`: `{"<id>": {"arquivo": "res://assets/audio/<id>.wav", "barramento": "efeitos|ambiente|musica|ui", "volume_db": n, "loop": bool, "variacoes"?: [...]}}`. Esse é o contrato que o AG01 (T-110) usa em paralelo; ids mínimos:
  - jogador: `passo_terra`, `passo_asfalto`, `passo_madeira` (2–3 variações cada), `respirar_ferido`, `dano_jogador`, `morte_jogador`
  - armas: `tiro_pistola`, `recarga_pistola`, `pistola_vazia`, `golpe_pe_de_cabra`, `empurrao`
  - infectados: `infectado_gemido` (loop curto), `infectado_alerta`, `infectado_ataque`, `infectado_dano`, `infectado_morte`, `ferido_fala` (murmúrio)
  - mundo: `porta_abrir`, `porta_trancada`, `forcar`, `item_pegar`, `documento_abrir`, `salvar`, `bau`
  - ui: `ui_mover`, `ui_confirmar`, `ui_voltar`
  - ambiente (loop): `amb_floresta`, `amb_vento`, `amb_chuva`, `amb_noite`, `amb_interior`
  - música (loop, discreta): `musica_menu`, `musica_tensao`
- Documentar em `docs/arte.md` (seção áudio). Testes: manifesto válido, todos os arquivos existem, duração e volume dentro de limites.

Em paralelo: AG01 (T-110, `src/`), AG02 (T-111, `src/ui/`). Não mexer em `src/`. Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
