# BRF-090 — T-094 (AG08): arte do bairro (exterior)

Base: decisão 56, kit em `scripts/art/iso/gerar_cenario_iso.py` / `kit_iso.json`, `docs/arte-kit-iso.md`, paleta da decisão 38.

Fazer (por script, determinístico):
- 6–7 fachadas de casa com arquitetura distinta (telhados, alturas, varandas, materiais), com porta de entrada.
- Pátios: cercas e portões, grama, varal, brinquedos, churrasqueira, galpão, carros na garagem, lixeiras, caixas de correio. Variedade suficiente para cada pátio parecer de uma família diferente.
- Rua: asfalto, calçada, meio-fio, postes, árvores, hidrante, barricadas, carros abandonados (reusar os do M5).
- Carro de polícia (porta aberta, interagível).
- Igreja por fora (fachada, torre, porta dupla, adro).
- Atualizar `docs/arte-kit-iso.md` com as peças novas.

O AG06 está escrevendo quem mora em cada casa na T-093; use traços genéricos agora, ajuste depois se for preciso. Não mexer em código de jogo, mapas ou textos. Pronto: kit regenerado, `--import` ok, `./scripts/test.sh` verde, prévia em `docs/arte/` ou no scratchpad. Sem git.
