# BRF-089 — T-093 (AG06): textos do M6

Base: decisões 52 e 56, `docs/roteiro.md` 7.5, `docs/narrativa.md`. Formato: `data/i18n/*_pt_BR.json` (veja `posto_pt_BR.json`: `falas`, `documentos`, `placas`).

Fazer, em `data/i18n/ruas_pt_BR.json` (novo):
- Placas das ruas (nomes de ruas do bairro, avisos de evacuação, igreja).
- 6–7 casas: para cada uma, quem morava e 1 traço que a arte possa mostrar (ex.: família com crianças, idoso sozinho, casa barricada). Liste isso também em `docs/narrativa.md` para AG08/AG07 usarem.
- 4–6 documentos (evacuação, semanas de reclamação sobre a água, decisão 48).
- Falas curtas do Jonah: carro de polícia e pistola, primeiro grupo de infectados, chegada à igreja, primeira noite (fim do Ato I, citar a Nora).
- Propor ajuste no roteiro 7.5 (abrigo = igreja) como texto no relatório; não edite `roteiro.md`.

Não mexer em código, mapas ou arte. Pronto quando o JSON for válido e `./scripts/test.sh` verde. Sem git.
