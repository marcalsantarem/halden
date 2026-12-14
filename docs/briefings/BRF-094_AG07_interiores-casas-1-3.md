# BRF-094 — T-097 (AG07): interiores das casas 1–3

Base: decisões 44, 56, 58; `docs/narrativa.md` (casas); textos `data/i18n/ruas_pt_BR.json`; peças da T-095 (`docs/arte-kit-iso.md` seção 11, prévias `docs/arte/m6/int_*`); padrão de `scripts/mundo/gerar_interiores.py` e dos interiores do posto.

Fazer: interiores `casa_aldin`, `casa_holm`, `casa_varga` (ids já usados pelas portas em `data/mundo/ruas.json`), cada um com arquitetura distinta e a fachada que a T-096 usou para a casa.
- Cômodos com `comodos`, sobrado com andar de cima se a fachada for sobrado (escada `escada_casa`).
- Mobília da família (Aldin: quarto dos meninos; Holm: galões e agenda; Varga: barricada por dentro, avó acamada).
- Documentos que ficam nessas casas (`agenda_holm` e os que a T-093 previu para elas); falas `casa_aberta`, `agua_galoes` etc. onde couber.
- Um item útil por casa no máximo (curativo ou balas), pouco.
- Rodar `gerar_ruas.py` para as 3 portas virarem `porta`. Testes como `test_posto.gd` (portas, volta, documentos, alcance).

Não mexer: `src/` (AG01/AG02 podem entrar depois), arte. Pronto: `--import` ok, `./scripts/test.sh` verde, captura em `docs/arte/m6/`. Sem git.
