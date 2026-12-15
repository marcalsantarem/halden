# BRF-125 — T-130 (AG03): validação enxuta do M8

Decisão 54. **Alvo: até ~15 minutos.**

1. Suíte uma vez (`./scripts/test.sh`) e build web uma vez (`./scripts/build_web.sh`, que já roda a checagem da página).
2. Servir `build/web` localmente e, no navegador:
   - página em PT e EN (PC 1280×720 e celular retrato/paisagem): textos, capturas, GIF, trailer toca, aviso de 16 anos, créditos;
   - JOGAR abre o jogo em `/jogar/`, idioma da página vale no jogo; créditos do jogo mostram "MARCALSANTAREM";
   - uma passada rápida de campanha nova até a primeira fala (sem erros no console);
   - app instalado/standalone vai direto ao jogo.
3. Conferir o deploy de dev (dev--halden-game.netlify.app) se acessível; se não for, dizer.
4. Até ~10 capturas em `docs/qa/m8/`. Relatório curto em `docs/qa/qa-M8.md`: veredito (pronto para publicar ou não), defeitos (gravidade, onde), o que não deu para ver.

Não corrigir nada. Em paralelo: AG04 edita só `docs/gdd.md`. Sem git.
