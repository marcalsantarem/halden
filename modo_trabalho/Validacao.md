# Validação

## O líder confere toda entrega

- O relatório do agente **não é prova**. Antes de commitar, o líder:
  - roda typecheck, a suíte inteira e o build ele mesmo;
  - confere a **contagem** de testes na linha "Tests" (se caiu ou não subiu como esperado, algum arquivo foi ignorado);
  - confere o `git status` (arquivos fora do escopo do briefing);
  - olha as **capturas** de tela pedidas no briefing e manda as relevantes ao dono.
- Se dois agentes trabalham em paralelo e um termina antes, o líder confere a entrega dele **isolada**: `git worktree add` no HEAD, copia só os arquivos daquela task, liga o `node_modules`, roda typecheck e suíte, e remove a worktree. Depois commita só aqueles caminhos.
- Falha causada pela mudança de outro agente (ex.: teste com uma lista antiga) o líder autoriza o agente certo a corrigir, ou corrige o mínimo e avisa.
- Tasks de dados e conteúdo usam o simulador (`npm run sim`, `sim:campaign`) e guardam o relatório em `docs/qa/sim/`.

## Validação do marco (QA)

A última task de cada marco é do **AG03 (QA)** com o líder. O QA:

- roda a suíte **uma vez** (decisão 18) e anota o total;
- confere typecheck, build, versão e tamanho do `dist/`;
- roda o simulador de campanha e confere a meta de partidas (decisões 137, 141);
- joga no navegador (Chrome headless) as regras novas, as telas novas e a integração; pode usar o save máximo e a velocidade alta;
- confere que um save da versão anterior carrega sem perda;
- tira capturas em 390×844 e 360×640;
- confere se o GDD bate com `src/data/` no que o marco mexeu;
- classifica as pendências conhecidas (o briefing já lista quais);
- escreve `docs/qa/qa-MN.md` com o **veredito**: passa / passa com ressalvas / não passa, achados com arquivo:linha, e um **roteiro curto para o dono** no celular;
- diz o que **não verificou** (celular real, toque, som, FPS).

O QA **não corrige**: reporta. Pode escrever testes novos que provam o defeito.

## Depois do veredito

- Cada achado vira uma task no mesmo marco ([Tasks.md](Tasks.md)), disparada com autorização do dono; o líder confere e marca no backlog.
- O que o dono adia vai para "Fora de marco" com o marco de destino.
- Em seguida: versão, PR quando o dono pedir, tag ([Deploy.md](Deploy.md)).
