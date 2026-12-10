# Decisões do dono

Regras do método (`modo_trabalho/`) mantêm a numeração do RuneSling e são citadas como "regra N do método". As decisões abaixo são do Ashford.

| Nº | Tema | Estado | Decisão | Origem |
|---|---|---|---|---|
| 1 | Bíblia do projeto | Decidido | `docs/roteiro.md` (rev. 2) e `docs/gdd.md` (1.0) são o documento principal. | Dono, 2026-12-08 |
| 2 | Produção de arte | Substituída pela 16 | O AG08 (Arte) gera sprites e tiles em pixel art por script; o dono aprova pelas capturas e pode retocar. | Dono, 2026-12-09 |
| 3 | Teste das versões | Substituída pela 19 | Build web da Godot publicado automaticamente a cada push na `dev`; o dono testa pelo link no PC e no celular. | Dono, 2026-12-09 |
| 4 | Linguagem | Decidido | GDScript na Godot 4. | Dono, 2026-12-09 |
| 5 | Time inicial | Decidido | Ativos: AG00, AG01 Gameplay, AG02 UI, AG03 QA, AG04 Sistemas, AG06 Narrativa, AG07 Arquiteto, AG08 Arte, AG11 Áudio. Reservados: AG05, AG09, AG10, AG12, AG13. | Dono, 2026-12-09 |
| 6 | Hospedagem do build web | Substituída pela 19 | Netlify, publicado a cada push na `dev`. O dono cria a conta e fornece o token. | Dono, 2026-12-09 |
| 7 | Cenário do M1 | Decidido | Sala de teste genérica com formas simples, sem esperar arte. | Dono, 2026-12-09 |
| 8 | Toque no M1 | Decidido | Controles de toque básicos (joysticks flutuantes) já no M1. | Dono, 2026-12-09 |
| 9 | Roadmap | Decidido | Roadmap de 9 marcos em `docs/roadmap.md` (M1 Base técnica e protótipo do combate até M9 Demo do Ato I) aprovado. | Dono, 2026-12-09 |
| 10 | Combate | Decidido | Híbrido: exploração em tempo real (luz, som, furtividade) e combate por turnos no próprio cenário. O AG04 propõe o sistema (T-001) para aprovação antes de alterar o GDD. | Dono, 2026-12-09 |
| 11 | Aprovação do combate | Decidido | A proposta `docs/design/combate-turnos.md` só será aprovada depois de o dono jogar um protótipo. O GDD não muda até lá. | Dono, 2026-12-09 |
| 12 | Tempo da rodada | Decidido | Sem tempo por padrão; "rodada com tempo" opcional nos ajustes. | Dono, 2026-12-09 |
| 13 | Chance de acerto | Decidido | Mostrada em 3 cores na mira (firme, incerto, difícil), sem número. | Dono, 2026-12-09 |
| 14 | Infectado derrubado | Decidido | O corpo some (substitui a recomendação do AG04 de deixar o corpo com detalhe pessoal). | Dono, 2026-12-09 |
| 15 | Protótipo HTML/JS do dono | Decidido | O protótipo em HTML/JS enviado pelo dono é adaptado ao combate por turnos só para testar a mecânica. É descartável: não entra no projeto Godot nem no repositório. | Dono, 2026-12-09 |
| 16 | Produção de arte | Decidido | Substitui a 2. O AG08 escreve scripts Lua para o Aseprite; o dono roda no Aseprite compilado na máquina dele, retoca e envia os arquivos (PNG/JSON ou .aseprite) no chat. Motivo: amostra por Python/Pillow reprovada (personagens, animação e estilo geral). | Dono, 2026-12-09 |
| 17 | Tamanho nos scripts de arte | Decidido | Só a T-009 (protagonista) gera prévias em 3 tamanhos para comparação. Depois que o dono escolher o tamanho, os scripts seguintes geram só esse tamanho. | Dono, 2026-12-09 |
| 18 | Tamanho dos personagens | Decidido | Personagens em 32×48 px (substitui os 24×32 do GDD 8.2, já atualizado). Scripts de arte seguintes geram só esse tamanho (decisão 17). | Dono, 2026-12-09 |
| 19 | Publicação por branch | Decidido | Substitui a 3 e a 6. Push na `dev` publica em https://dev--halden-game.netlify.app (teste); merge na `main` publica em https://halden-game.netlify.app (produção), como no método (Deploy.md). | Dono, 2026-12-09 |
| 20 | Tela cheia no celular deitado | Decidido | Largura interna acompanha a tela (mín. 320 px, sem máximo), escala fracionária com filtro nearest; telas mais estreitas que 320:216 ficam com faixas em cima e embaixo. | Dono, 2026-12-09 |
| 21 | Cura no M2 | Decidido | Só por itens, como no GDD 4.6: curativo +35 e kit médico +75. | Dono, 2026-12-09 |
| 22 | Morte no M2 | Decidido | Checkpoint automático (GDD 5): ao morrer, volta ao último checkpoint, antes de eventos importantes ou ao trocar de região. | Dono, 2026-12-09 |
| 23 | Corpo a corpo | Decidido | Faca desde o início; pé de cabra vira também arma, mais forte, sem deixar de ser ferramenta. Muda o GDD 4.7 no M2. | Dono, 2026-12-09 |
| 24 | Escopo do M2 | Decidido | Ajustes do protótipo (após o teste do dono), simulador de equilíbrio, cura, morte e checkpoint, infectados contornam paredes, corpo a corpo, GDD atualizado. | Dono, 2026-12-09 |
| 25 | Combate simplificado (T-032) | Decidido | Para o protótipo T-033: ações indisponíveis apagadas com o motivo; Atacar usa a arma em mãos (troca fora da vez); HP do infectado visível também no escuro; acerto a Longe sem Mirar fica ~40%. Aprovação final só depois de o dono comparar os dois modos. | Dono, 2026-12-09 |
| 26 | Combate padrão | Decidido | Depois de comparar, o dono prefere o combate anterior (clássico) como padrão; o simplificado fica disponível pelo botão MODO/F3 para refinar no futuro. Decisão 11 (aprovação do combate) segue aberta para refino. | Dono, 2026-12-10 |
| 27 | Troca de arma | Decidido | Trocar de arma é livre: não gasta a vez, dentro e fora da luta. | Dono, 2026-12-10 |
| 28 | Armas | Decidido | Substitui em parte a 23. Do mais fraco ao mais forte: pé de cabra, faca, pistola (substitui o revólver), rifle, metralhadora, magnum. Bazuca e escopeta saem. Ato I: pé de cabra e pistola. Ato II: faca e rifle. Ato III: metralhadora. Ato IV: magnum. Metas de equilíbrio por arma. GDD atualizado na T-029. | Dono, 2026-12-10 |
| 29 | Pé de cabra × faca | Decidido | Pé de cabra: menor dano, mas empurra o infectado (abre distância). Faca: maior dano, mas expõe mais o jogador (ex.: chance de contra-ataque/agarrão ao golpear). Inverte os números atuais (faca 8, pé de cabra 15). | Dono, 2026-12-10 |
| 30 | Teste isométrico | Decidido | Protótipo isométrico (pixel art, estilo Project Zomboid) da sala de teste, com sala e sprites gerados por código, ao lado do 2D atual; menu inicial "2D / ISOMÉTRICO" para comparar; REINICIAR volta ao menu. GDD (3/4) não muda até o dono escolher. | Dono, 2026-12-10 |
| 31 | Equilíbrio da T-042 | Decidido | Munição do Ato I fica em 36 (rebalancear depois). Duração das lutas contra 2 infectados está boa. Contra-ataque da faca vale mesmo quando o golpe erra. | Dono, 2026-12-10 |
| 32 | Visão isométrica | Decidido | O isométrico vira a visão oficial (aprovado no PC e no celular); o 2D fica no menu só para comparação. M3 = arte base iso: o dono faz a arte final no Aseprite (agentes dão guias, modelos e importação); cenários do M3: estrada, lanchonete e motel (floresta vai para o M5). | Dono, 2026-12-10 |
| 33 | Medidas da arte iso | Decidido | Tile iso 32×16 (paredes finas de 64 px na borda da célula); quadro do personagem 48×48 com pé em (24,46) (personagem continua 32×48); a sombra é desenhada pelo jogo, não pelo sprite. Pendentes: lista de animações, lanterna no espelho, bomba de gasolina, letreiros, prioridades do kit. | Dono, 2026-12-10 |
| 34 | Fim do 2D; menu | Decidido | A visão 2D sai do jogo (substitui a parte "2D no menu" da 32). Menu: SALA DE TESTE (sala iso de hoje, para testar combate e sistemas) e CAMPANHA (o mundo do M3: estrada, lanchonete, motel, para testar mundo e arte). | Dono, 2026-12-10 |
| 35 | Arte por script | Decidido | Substitui a parte "o dono faz a arte final" das decisões 32/33: os agentes geram a arte completa por script (modelos `.lua` do Aseprite); o dono só roda o script e exporta. | Dono, 2026-12-10 |
| 36 | Prólogo (M4) | Decidido | Abertura: tela curta (carro parado no deslizamento, 3h) e o jogador já anda. Falas do protagonista em caixa de diálogo com retrato. 3 a 4 documentos. Dormir na cama do motel: fade, "12h", a mesma campanha volta de dia com neblina e a placa da trilha liberada. | Dono, 2026-12-10 |
| 37 | Cenário da campanha v2 | Decidido | O cenário do M3 foi reprovado. Refazer seguindo as referências do dono (estilo Project Zomboid, só como referência de estilo; arte original): peças mais detalhadas e realistas; mapa maior e cheio de objetos; prédios e carros maiores em relação ao personagem (motel de 2 andares com passarela e escada, lanchonete maior); luz como está. | Dono, 2026-12-10 |
| 38 | Kit de cenário v2 | Decidido | Aprovado o kit v2 (T-066): tile 32×16 mantido, andar 76 px, carro ~2,6 personagens; paleta de 40 cores; sem vermelho (néons em âmbar apagado); textos do cenário em pt-BR (MOTEL, VAGAS, LANCHONETE, ESTRADA FECHADA). | Dono, 2026-12-10 |
| 39 | Sem fôlego | Decidido | A mecânica de fôlego sai do jogo: correr não cansa (só faz barulho), empurrar, recuar e fugir não custam nada, e o HUD perde os tracinhos. | Dono, 2026-12-10 |
| 40 | AG06 Narrativa ativo | Decidido | O AG06 (Narrativa) entra no time: história, glossário, falas e documentos. Assume a T-057 (textos do prólogo). | Dono, 2026-12-10 |
| 41 | Floresta (M5) | Decidido | A trilha leva a um mapa novo de floresta, carregado em seguida (sem tela de fim). Nenhum infectado: só sons sem origem (anéis de som visuais; áudio real no M8), cervo morto, cerca da Halden. Deslizamento é cena sem perigo: tremor, fade e a trilha atrás aparece soterrada. Pé de cabra pego na casa de manutenção força 1 a 2 passagens (cadeado/portão) para seguir até a estrada de serviço. | Dono, 2026-12-10 |
| 42 | M4 + M5 | Decidido | O M4 passa a ser "Prólogo e floresta" (v0.4.0) e absorve o antigo M5; a validação T-064 é cancelada e a T-074 valida tudo. Marcos seguintes renumerados: M5 Posto, M6 Primeiras ruas, M7 Polimento (áudio real), M8 Demo do Ato I. Na decisão 41, "fim do M5" vale como fim do M4 e "áudio no M8" como M7. | Dono, 2026-12-10 |
| 43 | Retrato e objetos do prólogo | Decidido | Aprovados o retrato do protagonista e os objetos de interação da T-060. | Dono, 2026-12-10 |
