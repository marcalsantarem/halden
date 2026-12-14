# BRF-101 — T-103 (AG03): validação enxuta do M6

Siga a decisão 54 e a seção "Validação enxuta" de `docs/agentes/AG03_qa.md`. **Alvo: até ~15 minutos.**

1. Suíte uma vez (`./scripts/test.sh`) e build web uma vez (`./scripts/build_web.sh`).
2. No navegador (PC, 1280×720), começando de um save na saída dos fundos do posto (ou nas ruas), uma passada por situação, só o que é novo no M6:
   - ruas: chegada, placas, viatura (pistola 7 balas na mão), primeiro grupo (fala ao ver), agachar (C) passando por um infectado, um tiro e o alerta;
   - 1 casa térrea e 1 sobrado (escada sobe/desce), pegar 1 item;
   - inventário (I), mapa (M), baú da igreja (guardar/retirar);
   - salvar na igreja; morrer uma vez e CONTINUAR volta à igreja;
   - colchonete: falas da primeira noite e "CONTINUA...".
3. Toque emulado (a UI de toque mudou: AGACHAR, ITENS, MAPA): só abrir os três botões, uma vez.
4. Até ~10 capturas em `docs/qa/m6/`. Relatório curto em `docs/qa/qa-M6.md`: veredito, defeitos (gravidade, onde), o que não deu para ver.

Não corrigir nada. Sem git.
