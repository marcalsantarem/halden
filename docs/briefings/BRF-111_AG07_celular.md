# BRF-111 — T-114 (AG07): celular

Decisão 62.

Fazer:
- Desempenho no mapa das ruas (`data/mundo/ruas*.json`, o maior): medir no build web (`./scripts/build_web.sh`) com Chromium headless em viewport de celular; reduzir o custo (desenho/culling, nós, sombras/luz, física) até ficar estável. Relatar antes/depois.
- PWA: manifesto, ícones, tela cheia/orientação paisagem, atualização da versão em cache (não ficar preso em build antigo).
- Revisão do toque: tamanhos e posições dos botões, área segura, nenhum gesto que vaze para a ação errada.
- Testes onde couber. Capturas em `docs/arte/m7/t114_*`.

Em paralelo: AG02 (tela de fim, `src/ui/` novos arquivos e `campaign.gd`/`prologue_flow.gd` no fim), AG06 (`data/i18n/`), AG04 (constantes de equilíbrio), AG08 (agachar, sprites do jogador). Evite esses pontos; se precisar, avise no relatório. Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
