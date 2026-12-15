# BRF-115 — T-119 (AG03): validação enxuta do M7

Siga a decisão 54 e a seção "Validação enxuta" de `docs/agentes/AG03_qa.md`. **Alvo: até ~15 minutos.**

1. Suíte uma vez (`./scripts/test.sh`) e build web uma vez (`./scripts/build_web.sh`).
2. No navegador (PC, 1280×720), uma passada por situação, só o que é novo no M7:
   - título (música), opções: mexer num volume, texto grande, trocar para ENGLISH; voltar para pt-BR no fim;
   - em inglês: uma fala, uma placa e um documento aparecem em inglês;
   - sons: passos, um tiro ou golpe, um som de UI;
   - pausa (Esc): continuar e voltar ao menu; créditos;
   - agachar (C): animação de agachado parado e andando;
   - fim do Ato I (começando de um save na igreja): colchonete → "FIM DO ATO I" → título; CAMPANHA mostra "ATO II EM BREVE"; REINICIAR SAVE limpa.
3. Toque emulado (celular paisagem): botão MENU abre a pausa; arrastar sobre um infectado não abre luta.
4. Até ~10 capturas em `docs/qa/m7/`. Relatório curto em `docs/qa/qa-M7.md`: veredito, defeitos (gravidade, onde), o que não deu para ver.

Não corrigir nada. Em paralelo: AG04 edita só `docs/gdd.md`. Sem git.
