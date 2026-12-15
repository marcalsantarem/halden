# BRF-110 — T-113 (AG06): tradução para inglês

Decisão 62 (demo em PT e EN, seletor no menu de opções já existe na T-111).

Fazer:
- Criar `data/i18n/<arquivo>_en.json` para todos os `*_pt_BR.json` (ui, prologo, floresta, posto, ruas), mesmas chaves, tom do roteiro (terror contido, frases curtas). Nomes próprios ficam.
- Conferir que a fonte pixel (`src/ui/pixel_font.gd`) tem todos os caracteres usados; evitar "…" e "@".
- Garantir que trocar o idioma nas opções troca tudo (UI, falas, documentos) e que chave faltando cai no pt-BR. Se o carregamento precisar de ajuste no código, mínimo e em `src/ui/ui_text.gd`.
- Teste que compara chaves pt_BR × en (nenhuma faltando). Captura de 2–3 telas em inglês em `docs/arte/m7/t113_*`.

Em paralelo: AG02 cria chaves novas em `ui_pt_BR.json` (tela de fim); traduza o que existir ao terminar e avise no relatório. Não mexa em outros arquivos. Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
