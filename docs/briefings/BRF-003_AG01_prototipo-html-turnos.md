# BRF-003 — AG01 — T-007 Protótipo HTML/JS do dono com combate por turnos
**Leia:** `docs/agentes/AG01_gameplay.md`; `docs/design/combate-turnos.md` (inteiro); `docs/decisoes.md` (12, 13, 14). Do protótipo, só o necessário: comece pelas listas de funções e estado e pelos trechos de combate, inimigos, entrada e HUD. **Regra:** respostas curtas; sem commit/push/branches.
**Atenção (dono):** o protótipo é **descartável**, só para testar a mecânica de combate. Nada dele entra no projeto Godot e nada vai para o repositório.
**Decisões do dono:** 12 — sem tempo por rodada (a opção com tempo pode ficar fora do protótipo); 13 — chance de acerto em 3 cores na mira (firme, incerto, difícil), sem número; 14 — o infectado derrubado some.
**Fazer:** no protótipo em `<scratchpad>/prototipo-turnos/` (`index.html`, `style.css`, `game.js`; original intocado em `<scratchpad>/prototipo-original/`):
(1) Manter a exploração em tempo real (movimento, lanterna, som, furtividade, mapa, documentos, itens).
(2) Trocar o combate em tempo real pelo modo turno da proposta: gatilhos (contato, emboscada, ataque surpresa, perseguição fora do turno), fim do encontro, ordem da rodada, faixas Perto/Médio/Longe com anéis, ações (atirar, mirar, recarregar, empurrar, recuar com "fantasma", item, lanterna, ficar quieto, falar só se houver estágio 1, fugir), agarrão, fôlego, fórmula de acerto, dano fixo, barulho trazendo reforços com aviso na borda, intenção visível só em infectados iluminados.
(3) Mapear os inimigos existentes do protótipo para os tipos da proposta (comum, corredor; agachado/incubação só se já houver algo equivalente). Usar os números do Ato I da seção 11; para outras armas já existentes, o esboço da seção 11.
(4) Controles: PC (mouse e teclado da seção 10) e toque (botões contextuais que somem quando indisponíveis). O mundo continua animado entre as rodadas (chuva, gemidos).
(5) Remover contagem de abates da tela final se houver.
(6) Testar com Playwright (Chromium já instalado; `require('playwright')`): abrir sem erros no console, entrar num combate, executar cada ação ao menos uma vez, capturas em 390×844 deitado (844×390) e 1280×720, salvas em `<scratchpad>/prototipo-turnos-capturas/`.
(7) Gerar `<scratchpad>/prototipo-turnos.zip` contendo a pasta `prototipo-turnos/` e um `LEIA-ME.txt` curto em pt-BR (como abrir, controles do turno, o que mudou).
`<scratchpad>` = `/tmp/claude-0/s/096661945774/scratchpad`.
**Permitido:** só dentro de `<scratchpad>/prototipo-turnos/`, `<scratchpad>/prototipo-turnos-capturas/`, `<scratchpad>/prototipo-turnos.zip` e scripts de teste em `<scratchpad>/testes-prototipo/`. **Proibido:** o repositório `/home/user/halden` inteiro e `<scratchpad>/prototipo-original/`.
**Pronto quando:** sem erros no console; todas as ações executadas no teste; zip gerado.
**Entrega:** até 8 linhas: o que mudou, mapeamento de inimigos e armas, desvios da proposta, capturas mais relevantes (caminhos), o que não foi verificado.
