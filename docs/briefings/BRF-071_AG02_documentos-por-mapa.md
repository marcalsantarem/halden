# BRF-071 — AG02 — T-075 Documentos do mapa atual
**Leia:** `docs/agentes/AG02_ui.md`; decisão 42; `src/ui/reading_state.gd`, `reading_view.gd`, `game_ui.gd`; `src/match/campaign.gd` (linhas ~121–135: textos do mapa entram nas Interactions; ~358: contador); `data/i18n/floresta_pt_BR.json`. **Regra:** respostas curtas; sem commit/push/branches/`git add`/`git rm`. Em paralelo: AG01 (T-073) e AG07 (T-076) mexem em `src/match/` e `data/mundo/`.
**Problema:** `show_document(id)` só procura em `prologo_pt_BR.json`; os 3 documentos da floresta (`ordem_servico`, `aviso_cerca`, `anotacao_trabalhador`) não abrem.
**Fazer:** a UI passa a aceitar outras fontes de texto: `GameUi.add_text_source(path)` (ou receber o dicionário do documento direto: `show_document(id, data := {})`) — escolha o mais simples e ligue em `campaign.gd` com uma linha (Edit pontual) onde os textos do mapa são carregados. Contador "DOCUMENTOS n/total" soma prólogo + floresta (total = 7) ao longo da campanha. Testes.
**Permitido:** `src/ui/`, `campaign.gd` (só a ligação), `tests/ui/`. **Proibido:** textos, `data/mundo/`, outros arquivos de `src/match/`.
**Pronto quando:** documento da floresta abre em teste; `./scripts/test.sh` passa.
**Entrega:** até 5 linhas.
