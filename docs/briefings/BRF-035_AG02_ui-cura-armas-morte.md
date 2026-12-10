# BRF-035 — AG02 — T-026 Interface de cura, troca de arma e tela de morte
**Leia:** `docs/agentes/AG02_ui.md`; `docs/design/combate-turnos.md` seção 14; decisões 21–23, 25, 26. API pronta: `player.weapons`, `player.equipped`, `player.equip(id)->bool`, `player.usable_heals()`, `player.item_count(id)`, `player.use_item(id)`, sinais `healed(item, amount)` e `weapon_changed(id)`; `tc.weapon()`; `info.weapon`/`info.melee` no ataque; `room.checkpoint_reached(id)`, `room.continue_from_checkpoint()->bool`, `room.has_checkpoint()`, `room.restart()`. **Regra:** respostas curtas; sem commit/push/branches. Outros agentes trabalham em paralelo; não toque fora do permitido. Se precisar de algo fora, descreva no relatório.
**Fazer:**
(1) HUD: arma em mãos (ícone/nome; munição só para o revólver), contagem de curativo e kit.
(2) Troca de arma: tecla (ex.: 1/2/3 ou Tab fora da luta… escolha sem conflito) e botão de toque; livre, sem gastar a vez, dentro e fora da luta.
(3) Cura fora da luta: botão CURA no toque (Q no PC já existe) + mensagem "+35" ao curar; na luta, a ação Item escolhe curativo/kit (clássico e simples).
(4) Com faca/pé de cabra, ATACAR não vira RECARREGAR (`SimpleCombat.button_action`) e o clássico não oferece recarga automática; motivos `nobody_near`/`far`/`no_stamina` apagam o botão.
(5) Aviso "CHECKPOINT" ao `checkpoint_reached`.
(6) Tela de morte: "CONTINUAR" (checkpoint, se houver) e "RECOMEÇAR"; teclado e toque.
Textos em `data/i18n/`.
**Permitido:** `src/ui/`, `tests/ui/`, `data/i18n/`. **Proibido:** o resto.
**Pronto quando:** `./scripts/test.sh` passa; capturas 844×390 (HUD com faca, cura, morte) em `/tmp/claude-0/s/096661945774/scratchpad/t026/`.
**Entrega:** até 5 linhas.
