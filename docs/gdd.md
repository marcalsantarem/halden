# ASHFORD
## Game Design Document (GDD)
**Versão:** 1.5 — 15/12/2026 (M8: demo do Ato I v1.0.0 publicada no Netlify, página de apresentação PT/EN, material de divulgação, aviso de 16 anos, créditos; decisões 67 a 70)  
**Versão anterior:** 1.4 — 14/12/2026 (M7: áudio por script, menus, tela "FIM DO ATO I", inglês, celular, equilíbrio, agachar; decisões 61 a 65)  
**Status:** Ato I publicado como demo v1.0.0 (M8); Atos II a V em pré-produção  
**Documento irmão:** `roteiro.md` (história, lore e personagens)

---

# 1. Visão geral

## 1.1. Resumo

Ashford é um survival horror visto de cima, em pixel art isométrica (decisão 32). A exploração é em tempo real e o combate é por turnos no próprio cenário (decisão 10). Uma pessoa comum, Jonah Kerr (decisão 49), fica presa numa cidade isolada por deslizamentos e tomada por moradores infectados por um tratamento experimental. O jogador explora uma cidade semiaberta, sobrevive com recursos limitados e descobre, por documentos e encontros, o que a empresa Halden escondeu.

## 1.2. Ficha

| Item | Definição |
|---|---|
| Gênero | Survival horror isométrico (decisão 32), campanha semiaberta |
| Protagonista | Jonah Kerr, homem, ~40 anos, mecânico, separado; viaja para o aniversário da filha Nora (decisões 46 e 49; `roteiro.md` 6) |
| Câmera | Isométrica em pixel art (estilo Project Zomboid), próxima do personagem (decisão 32). A visão 2D saiu do jogo (decisão 34) |
| Combate | Híbrido: exploração em tempo real, luta por turnos no mesmo cenário (decisões 10 e 26) |
| Referências | Resident Evil 1 a 3, Silent Hill, Darkwood |
| Plataformas | PC (Steam), navegador, celular (modo paisagem; instalável como app pelo navegador, 10.4) |
| Idiomas | Português e inglês, com seletor nas OPÇÕES (decisões 62 e 63; 8.6) |
| Motor | Godot 4 |
| Equipe | 1 pessoa |
| Prazo | 6 a 12 meses para a primeira versão jogável |
| Primeira versão | Ato I completo (cerca de 40 minutos): demo v1.0.0, publicada no M8 (seção 11.1) |
| Modelo | Ato I gratuito como demo; jogo completo pago |
| Classificação | Recomendado para maiores de 16 anos (terror, violência e sangue; decisão 68) |

## 1.3. Pilares de gameplay

1. **Luz é segurança.** A lanterna e as poucas luzes da cidade definem o que o jogador vê. O escuro esconde ameaças.
2. **Som é risco e informação.** Tiros e corridas fazem barulho e atraem infectados. Os infectados também fazem barulho, e as ondas de som revelam onde estão no escuro.
3. **Uma pessoa comum.** Sem habilidades especiais. O jogador depende de armas encontradas (de fogo e brancas, seção 6), de recursos limitados e de evitar confrontos: empurrar e fugir são sempre opções.
4. **Cidade que se abre.** O mapa é interligado, com atalhos e áreas bloqueadas que se abrem com ferramentas e chaves.
5. **O terror cresce com o tempo.** Dias mais calmos para explorar, noites mais perigosas.

---

# 2. Loop de jogo

**Loop principal (minutos):** explorar um local → encontrar recursos, documentos e caminhos → decidir entre enfrentar (combate por turnos, 4.5), contornar ou fugir dos infectados → chegar a um abrigo seguro.

**Loop de progressão (horas):** encontrar uma ferramenta ou chave → abrir uma nova região ou atalho → descobrir parte da história → avançar para a próxima rota de saída.

---

# 3. Controles

| Ação | PC | Celular |
|---|---|---|
| Andar | WASD ou setas | Joystick esquerdo |
| Correr | Shift | Joystick esquerdo até a borda |
| Agachar (liga/desliga; correr levanta) | C | Botão AGACHAR |
| Mirar | Mouse | Joystick direito (com leve ajuda de mira) |
| Atacar (abre o combate) | Clique esquerdo | Empurrar o joystick direito além da metade |
| Interagir | E ou Espaço | Botão USAR (acende quando há algo por perto) |
| Recarregar | R | Botão RECAR. |
| Trocar arma | X ou roda do mouse | Botão ARMA (livre, também na luta; decisão 27) |
| Lanterna | F | Botão LUZ |
| Curar | Q | Botão CURA |
| Pausa (CONTINUAR, OPÇÕES, MENU INICIAL) | Esc (Start no controle) ou botão MENU (canto superior direito) | Botão MENU |
| Inventário | I | Botão ITENS (abaixo do MENU) |
| Mapa | M | Botão MAPA (abaixo do MENU) |

**Tela de título (decisões 34 e 62, 8.6):** SALA DE TESTE (sala iso para testar combate e sistemas) e CAMPANHA; embaixo, OPÇÕES, CRÉDITOS e REINICIAR SAVE (só com save). PC: setas e Enter, ou clique; controle: direcional e A; celular: toque.

No celular, o jogo pede para girar o aparelho e entra em tela cheia. Os joysticks aparecem onde o polegar toca.

**No combate:** cada ação é um botão na tela (PC: clique ou atalhos de letra: clique esquerdo ataca, direito mira, R recarrega, E usa/empurra, Q cura, F lanterna, C quieto, Shift foge; WASD ou setas e Enter ou clique para recuar; 1 e 2 escolhem curativo ou kit; celular: toque). Não há teclas numéricas para as ações. Alvo: tocar ou clicar no infectado (Tab alterna no PC); sem escolha, vale o mais perto. Ações indisponíveis ficam apagadas com o motivo. F3 troca o modo de combate fora da luta (só no PC; não há botão MODO) (4.5, decisão 26).

---

# 4. Mecânicas

## 4.1. Movimento

- Andar: 72 px/s. Correr: 114 px/s. Agachado: 38 px/s (4.4).
- Correr não cansa, mas faz barulho a cada passo (decisão 39: o jogo não tem fôlego). Andar e agachar são silenciosos.
- No combate, empurrar, recuar e fugir não custam nada. Fugir exige ninguém a Perto, com exceções (decisão 55, 4.5).

## 4.2. Lanterna e luz

- A lanterna ilumina em cone (cerca de 210 px) e é bloqueada por paredes e árvores. Ilumina também a face das paredes à frente.
- O cômodo onde o jogador está fica visível na penumbra, mas só o que está na linha de visão.
- Fontes de luz do cenário: lâmpadas (algumas piscando), luzes de emergência, postes, faróis de carros.
- Desligar a lanterna reduz a distância em que os infectados percebem o jogador. É a base da furtividade.

## 4.3. Som e ondas

- Ruídos geram ondas brancas visíveis na tela.
- Tiro: raio de cerca de 200 px. Corrida: cerca de 85 px por passo. Andar e agachar: sem barulho. Portas e eventos: variável.
- Infectados dentro do raio (ou com linha de visão até a origem) ficam alertas e vão investigar o som (4.4).
- Infectados também emitem gemidos periódicos. Quando gemem, aparecem como silhueta escura com olhos vermelhos, mesmo fora da luz.

## 4.4. Furtividade

Números em `src/match/perception.gd` e `src/match/infected.gd` (T-100). Vale nos mapas da campanha; a sala de teste segue com a percepção por proximidade.

- **Agachar (C / botão AGACHAR):** anda a 38 px/s, sem barulho, e os infectados só o veem de mais perto. Correr levanta. Animação própria de agachado, parado e andando, 8 direções (decisão 64).
- **Visão em cone:** cada infectado vê pela direção em que olha (meia abertura de ~52°), até 150 px com o jogador visível (dia, ou com luz nele). À noite com o jogador sem luz, o alcance cai a 45%; agachado, a 55% (os dois se somam). Paredes e prédios cortam a linha de visão.
- **Em volta:** fora do cone, o infectado sente o jogador encostado (22 px; agachado, 12 px).
- **Barulho:** corrida e tiro (4.3) alertam quem está no raio.
- **Estados:** calmo (vagando ou parado) → ao ver ou ouvir, **alerta**: vai **investigar** o ponto (espera ~3 s lá e volta ao repouso se não achar nada) → investigando, se vê o jogador por 0,6 s, **persegue** → daí o combate por turnos. Eles contornam paredes e obstáculos (decisão 24).
- **Aviso discreto:** anel no infectado, âmbar (ouviu ou desconfiou) e vermelho (viu e persegue).
- **Gatilho do combate:** infectado perseguindo com linha de visão a até cerca de 180 px, ou o jogador ataca. Entram na luta os alertas a até 200 px. Se o jogador estava no escuro ou correndo, é **emboscada**: os infectados agem primeiro.
- **Primeiro grupo (T-100):** ao ver o grupo do marco `grupo` das ruas, Jonah comenta (`infectados_grupo_ver`); depois de derrotá-lo ou contorná-lo, outra fala (`infectados_grupo_depois`). Uma vez cada, salvo no save.

## 4.5. Combate

Detalhes e números: `docs/design/combate-turnos.md`, `docs/design/combate-simplificado.md`, `docs/design/equilibrio-m2.md`, `docs/design/equilibrio-m7.md` (equilíbrio aprovado, decisão 65) e `data/combate_ato1.json`.

- **Híbrido (decisão 10):** ao começar a luta, o mundo congela no mesmo cenário, sem trocar de tela. Cada rodada: o jogador faz 1 ação e depois os infectados agem. Sem tempo por rodada; "rodada com tempo" é opcional nos ajustes (decisão 12).
- **Distância em 3 faixas:** Perto (até 40 px), Médio (até 110 px), Longe (até 200 px).
- **Modo clássico (padrão, decisão 26):** Atacar, Mirar (+20 no próximo tiro), Recarregar, Empurrar, Recuar, Item, Lanterna, Ficar quieto, Falar (acalma o estágio 1) e Fugir.
- **Modo simplificado (F3, decisões 25 e 26):** só Atacar (vira Recarregar com a arma vazia), Empurrar, Item e Fugir; ordem da rodada e HP do infectado sempre visíveis, também no escuro. Fica disponível para refino futuro; a aprovação final do combate segue aberta (decisões 11 e 26).
- **Acerto:** base Perto 85%, Médio 65%, Longe 40%; −25 com o alvo no escuro; −15 com vida abaixo de 35. Mostrado em 3 cores na mira (firme, incerto, difícil), sem número (decisão 13). Dano fixo por arma (×1,5 a Perto com arma de fogo): só o acerto é sorteado.
- **Atacar usa a arma em mãos.** Trocar de arma é livre: não gasta a vez, dentro e fora da luta (decisão 27).
- **Corpo a corpo (decisões 23, 29 e 31):** a Perto, com arma branca.
  - **Pé de cabra:** menor dano, mas o golpe que acerta empurra o infectado (abre distância) e solta um agarrão.
  - **Faca:** maior dano, mas expõe: todo golpe, mesmo errado, dá ao infectado que sobrevive chance de contra-atacar na hora.
- **Empurrão:** sempre disponível a Perto, sem arma. Afasta, atordoa (o comum 2 rodadas, decisão 65; o ferido do posto 1) e solta um agarrão. Sem dano e sem custo. Não atordoa quem estava atordoado na rodada anterior, para a luta não travar (decisão 55).
- **Fugir (decisão 55):** exige ninguém a Perto; vale também logo após um recuo que andou (≥ 12 px) ou um empurrão que atordoou, e com o alvo atordoado a Perto. Agarrado nunca foge.
- **Agarrão:** o infectado comum agarra ao atacar. Agarrado, o jogador só empurra ou ataca quem o agarra; outra escolha leva dano extra.
- **Barulho:** cada ação gera a onda de som do 4.3; infectados próximos ficam alertas e chegam como reforço.
- **Fim da luta:** nenhum infectado alerta por perto. O tempo real volta sem transição. O infectado derrubado some (decisão 14). Matar não dá pontos nem experiência.
- Munição suficiente para enfrentar a maioria dos inimigos, mas não todos. Fugir deve ser uma opção válida.

## 4.6. Vida e cura

- Vida de 100. Abaixo de 35, batimento cardíaco e bordas da tela escurecidas.
- O dano vem dos ataques dos infectados no combate (4.5).
- **Cura só por itens (decisão 21):** curativo +35, kit médico +75. Na luta, curar gasta a vez; fora dela, cura a qualquer momento.
- Não há barra de infecção. Contágio do protagonista é apenas evento de roteiro (ver `roteiro.md`, seção 4.3).

## 4.7. Ferramentas e chaves

- **Pé de cabra:** força portas emperradas, cadeados e tábuas. Abre atalhos e áreas opcionais. Também é arma branca (decisões 23 e 29; ver 4.5 e 6).
- **Chaves e itens de missão:** chaves, cartões, fusíveis. Ficam num espaço separado do inventário.
- Portas trancadas aparecem em vermelho no mapa.

## 4.8. Inventário

- **Sem limite de espaços (decisão 60).** Sai o limite de 6 espaços da versão 1.2.
- **Tela de inventário (I / botão ITENS, T-101):** armas (EQUIPAR), balas, curativo e kit (USAR), lanterna e DOCUMENTOS n/total (LER abre a lista dos já pegos, cada um na tela de leitura).
- **Baú global:** todos os baús compartilham o mesmo conteúdo (vai no save). O primeiro fica na sacristia da igreja. A tela mostra MOCHILA e BAÚ lado a lado; escolher um item o leva para o outro lado.
- Documentos e itens de missão não entram no baú.

## 4.9. Salvamento

- **Abrigos seguros:** salvamento manual (a cama do motel é o primeiro).
- **Checkpoints automáticos (decisão 22):** antes de eventos importantes e ao trocar de região. Pensado para sessões curtas no celular.
- Ao morrer, o jogo volta ao último checkpoint.
- **Fim do Ato I (decisão 62, T-112):** o save é mantido, com a marca `ato1_concluido`, inventário e estado do mundo intactos, para o Ato II. Com a marca, CAMPANHA não reabre a partida: mostra "FIM DO ATO I" e "ATO II EM BREVE". REINICIAR SAVE apaga tudo.
- **Ajustes** (volumes, tamanho do texto, idioma) ficam num arquivo próprio (`user://ajustes.cfg`), fora do save da partida.

## 4.10. Mapa

- **Tela de mapa (M / botão MAPA, T-101):** planta simples dos mapas já visitados, o atual primeiro, com a posição do jogador, portas, baús e nomes das placas. Mapas não visitados não aparecem.
- Previsto, ainda não feito: mapa de região encontrado no cenário (placas, plantas de evacuação, mapas turísticos), portas trancadas em vermelho e objetivos marcados.

## 4.11. Documentos

- Bilhetes, prontuários, recortes de jornal, gravações e mensagens de rádio.
- Abrem numa tela de leitura com contador ("Documento 3 de 8").
- São a principal fonte da história e devem contar histórias menores dos moradores, não só a conspiração.

## 4.12. Dia e noite

- O período do dia é definido pelo roteiro de cada trecho, não por um relógio contínuo.
- **Dia:** menos infectados nas ruas, mais lentos e menos atentos. Luz ambiente mais alta.
- **Noite:** mais infectados, alcance de percepção maior, luz ambiente baixa.

## 4.13. Mapas e interiores

- **Interiores em mapas próprios (decisão 44):** ao passar pela porta, fade e o mapa troca para o interior; ao sair, o jogador volta para a frente da porta.
- Prédios vistos por fora ficam fechados (o telhado não some).
- As interações de dentro (telefone, caixa, rádio, livro, cama, pé de cabra etc.) ficam nos interiores.
- Trocar de mapa (trilha → floresta, interiores, entrada de Ashford) é carregamento direto, sem tela de fim (decisão 41).
- **Andar de cima (decisão 59):** o andar de cima de um sobrado é um mapa separado (`casa_<família>_cima`), ligado pela escada: pisar nela sobe ou desce, como uma porta.

---

# 5. Inimigos

Os infectados são pessoas vivas (ver `roteiro.md`, seção 4). Mantêm aparência humana, com roupas do cotidiano, uniformes e roupas de hospital.

| Inimigo | Estágio | Comportamento | Vida | Passo / dano por rodada | Aparece |
|---|---|---|---|---|---|
| Infectado em incubação | 1 | Fala, pede ajuda, ataca de repente. Pode ser acalmado (Falar), exceto o homem ferido do posto (decisão 50). Só em cenas de roteiro. | 20 | 50 px / 10 | Ato I (posto: só o homem ferido) |
| Infectado comum | 2 | Lento, vaga ou fica parado olhando para um lado; reage muito ao som. Vê em cone, investiga, persegue e agarra (4.4). Empurrão o atordoa 2 rodadas (decisão 65). | 30 | 40 px / 15 | Ato I (primeiras ruas: cerca de 10, decisão 56) |
| Infectado agachado | 2 | Comendo ou parado; percebe menos, dá o bote quando incomodado. | 30 | 50 px / 20 no bote, 15 depois | A definir (não entrou no M6) |
| Corredor | 2 | Parado até ouvir algo, então grita, corre muito e salta para trás. | 20 | 110 px / 12 | Ato II (decisão 56) |
| Colapsado | 3 | Espasmos, movimento imprevisível, muita resistência; tiros não o empurram. | 100 | 0, 40 ou 90 px (sorteio) / 25 | Atos III a V |

Vida em pontos (`data/combate_ato1.json`): o comum cai com 2 tiros de pistola ou 3 golpes de pé de cabra.

Variações de roupa e cor a partir de um mesmo corpo aumentam a variedade sem novas animações.

---

# 6. Armas e itens

**Armas (decisão 28),** do mais fraco ao mais forte. Bazuca e escopeta não entram no jogo. Ver 4.5.

| Arma | Ato | Tipo | Números (Ato I) | Função |
|---|---|---|---|---|
| Pé de cabra | I (casa de manutenção, floresta) | Branca e ferramenta | Dano 10; empurra 56 px | Golpe que abre distância e solta agarrão; força passagens (4.7) |
| Faca | II | Branca | Dano 15; contra-ataque 25%, mesmo errando | Mais dano, mais exposição |
| Pistola | I (viatura Unidade 4, nas ruas; decisões 52 e 58) | Fogo | Dano 15 (×1,5 a Perto); 6 balas no pente; recarga 3 por rodada; barulho 200 px | Primeira arma de fogo (substitui o revólver). Vem com 7 balas (pente cheio + 1; decisão 57) e vai direto para a mão |
| Rifle | II | Fogo | A definir | Longa distância |
| Metralhadora | III | Fogo | A definir | Rajada; gasta muita munição |
| Magnum | IV | Fogo | A definir | Dano muito alto; munição rara |

Números dos Atos II a IV: propostas em `docs/design/equilibrio-m2.md`, a validar quando esses atos tiverem inimigos e suprimento.

**Itens:**

| Item | Onde aparece primeiro | Função |
|---|---|---|
| Sinalizador | Ato II | Luz forte que afasta infectados por alguns segundos |
| Curativo | Desde o Ato I (o primeiro na gaveta do caixa do posto; decisão 50) | +35 de vida (decisão 21) |
| Kit médico | Desde o Ato I | +75 de vida (decisão 21) |
| Lanterna | Carros (Ato I) | Luz; sem bateria limitada |
| Balas (avulsas) | Ruas, nas casas (Ato I) | Munição da pistola; raras nas casas (decisão 59) |

---

# 7. Level design do Ato I

Duração estimada: 40 minutos. O Ato I vai das 3h da madrugada ao anoitecer do primeiro dia. **Status:** completo e publicado como demo gratuita v1.0.0 (M8, decisão 67; 11.1).

| Trecho | Marco | Hora no jogo | Tempo de jogo | O que acontece | Mecânica ensinada | Inimigos |
|---|---|---|---|---|---|---|
| Estrada e parada | M4 | 3h | 0–3 min | Tela curta do carro parado no deslizamento; lanchonete e motel escuros, dois carros abandonados (decisão 36) | Andar, interagir | Nenhum |
| Carros | M4 | 3h | 3–4 min | Lanterna no porta-luvas de um dos carros | Lanterna | Nenhum |
| Lanchonete e motel (interiores) | M4 | 3h | 4–8 min | Telefone mudo, sinais de fuga, rádio chiando. Jonah dorme na cama do motel | Documentos, salvar, portas-transição (4.13) | Nenhum |
| Manhã | M4 | 12h | 8–10 min | Fade, "12h": a mesma parada de dia, neblina, placa da trilha liberada (decisão 36) | — | Nenhum |
| Floresta | M4 | 12h–15h | 10–18 min | Mapa próprio: madeireira, cervo morto, cerca da Halden, sons sem origem (decisão 41) | Ondas de som | Nenhum |
| Casa de manutenção (interior) | M4 | — | 15–17 min | Pé de cabra, bilhete de madeireiro; o pé de cabra força 1 a 2 passagens (cadeado/portão) | Ferramentas | Nenhum |
| Deslizamento | M4 | — | 18 min | Cena sem perigo: tremor, fade e a trilha atrás aparece soterrada (decisão 41) | — | Nenhum |
| Estrada de serviço | M4 | 15h | 18–22 min | Portões da Halden abertos até a entrada de Ashford | — | Nenhum |
| Entrada de Ashford e posto | M5 | 15h–17h | 22–30 min | Mapa curto (carros abandonados, malas, barreiras tombadas) e posto; loja e sala do gerente são interiores. Homem ferido fala uma ou duas linhas e ataca, sem opção de acalmar; só um curativo na gaveta do caixa; rádio oficial interrompido; saída pelos fundos (decisão 50) | Combate por turnos: empurrar, golpear com o pé de cabra, fugir; derrota = morte e checkpoint | Só o homem ferido (1 em incubação) |
| Primeiras ruas (Bairro Vale Norte) | M6 | 17h–19h | 30–40 min | A luz cai; 5 quadras, 7 casas exploráveis com pátios; documentos da evacuação e da água; pistola na viatura Unidade 4, antes do primeiro grupo de infectados (decisões 52, 56 e 58) | Furtividade (agachar, cone de visão), inventário, tela de mapa; atirar, recarregar, barulho do tiro | Cerca de 10 comuns |
| Abrigo (Igreja da Colina) | M6 | 19h | 40 min | Igreja vazia, primeira noite, aniversário da Nora. Deitar no colchonete dispara as falas da primeira noite e a tela "FIM DO ATO I"; depois volta ao título, com o save mantido (decisão 62, 4.9) | Abrigo seguro, baú | — |

**Recursos no Ato I (decisão 61):** 36 balas, 3 curativos e 1 kit, todos no M6 menos o curativo do posto. Pé de cabra (casa de manutenção, floresta); pistola com 7 balas na viatura das ruas (decisões 52 e 57), o único item antes do primeiro grupo; munição recompensa a exploração (29 balas): casas Aldin (3, criado-mudo), Varga em cima (3), Fenwick em cima (3, guarda-roupa), Quill (2), Dunn (2); pátios das ruas (12): cortador de grama dos Holm, churrasqueira dos Strand, caixas da mudança dos Fenwick, casinha do cachorro dos Dunn (3 cada); sacristia da igreja (4). Curativos: caixa do posto (decisão 50), armário do banheiro do Holm (em cima) e remédios do menino nos Strand. Kit: armário da sacristia. Cerca de 10 comuns nas ruas (2 tiros cada): ainda não dá para matar todos, contornar é parte do plano. Na igreja dá para salvar à mão, diante do altar. Documentos espalhados pelas ruas, casas e igreja (contador na tela de leitura). O posto não tem arma de fogo nem munição (decisão 50).

**Equilíbrio aprovado (decisão 65, `docs/design/equilibrio-m7.md`):** quem luta contra o primeiro grupo (3 comuns, só as 7 balas) morre ~15% das vezes; quem contorna chega à igreja com 18 a 33 balas sobrando, que ficam de reserva para o Ato II (decisão 61 mantida); o pé de cabra contra 1 comum custa ~8 de vida.

**Curva de tensão:** calma e solidão até o minuto 18 (deslizamento, sem perigo) → estranheza na estrada de serviço e na entrada de Ashford → primeiro susto real no posto (minuto 25), só com empurrão e pé de cabra → primeira arma de fogo e subida constante nas ruas ao anoitecer → alívio no abrigo.

**Locais do Ato I:**

| Local | Mapa | Interiores (decisão 44) | Marco |
|---|---|---|---|
| Parada da estrada (estrada, deslizamento, estacionamento, carros) | Campanha | Lanchonete (salão, balcão, cozinha, banheiros, depósito); motel (recepção, corredor e todos os quartos num mapa) | M4 |
| Floresta (trilha, talhão 7, cervo, cerca da Halden, estrada de serviço) | Floresta | Casa de manutenção | M4 |
| Entrada de Ashford e Posto Serra Norte | Entrada de Ashford | Loja e sala do gerente | M5 |
| Bairro Vale Norte (ruas das Tílias, do Moinho, da Igreja, Alta e Travessa da Fonte; viatura Unidade 4) | Ruas | Casas Aldin, Holm, Varga, Fenwick, Quill, Dunn e Strand; andar de cima em mapa separado nos sobrados Holm, Varga e Fenwick (decisão 59). A casa Varga se entra pelos fundos: a porta da frente está barricada | M6 |
| Igreja da Colina (abrigo da primeira noite) | Ruas | Igreja: nave, altar, sacristia com o baú, colchonete do fim do Ato I | M6 |


---

# 8. Direção de arte

## 8.1. Estilo

- Pixel art isométrica, no estilo de Project Zomboid (decisão 32). A visão 2D em 3/4 do M1 saiu do jogo (decisão 34).
- Arte completa gerada pelos agentes por script; o dono só roda o script e exporta (decisão 35). O kit de cenário v2 sai pronto em PNG, com paleta `.gpl` para retoque no Aseprite (`docs/arte-kit-iso.md`).
- Atmosfera fria e úmida: chuva, neblina e sujeira. Vermelho reservado para sangue e olhos dos infectados; o cenário não usa vermelho (néons em âmbar apagado; decisão 38) e a cor `sangue` (5a201b) é de uso restrito: cervo morto e marcas de sangue (decisão 45).
- A imagem de referência original define o tom: câmera próxima, interiores sujos e iluminação pela lanterna.

## 8.2. Especificações

| Elemento | Especificação |
|---|---|
| Resolução interna | 216 px de altura; largura acompanha a tela (mínimo 320 px, sem máximo); tela cheia, ampliada sem suavização, escala fracionária; telas mais estreitas que 320:216 ganham faixas em cima e embaixo (decisão 20) |
| Projeção | Isométrica 2:1; tile do chão 32×16, célula do mundo de 16 px (≈ 0,6 m); paredes finas de 64 px na borda da célula no protótipo (decisões 33 e 38) |
| Personagens | 32 × 48 px (decisão 18) em quadro 48 × 48 com o pé em (24, 46); a sombra é desenhada pelo jogo (decisão 33); 8 direções; animações da decisão 53 + agachado parado e andando (decisão 64) |
| Escala do cenário (kit v2) | Andar de 76 px (1,6 personagem); motel de 2 andares com passarela e escada; carro de 7 × 3 células (~2,6 personagens na tela) (decisão 38) |
| Textos do cenário | Em pt-BR (MOTEL, VAGAS, LANCHONETE, ESTRADA FECHADA) (decisão 38) |
| Paleta | Cenário da parada: 40 cores (kit v2, decisão 38) + `sangue` de uso restrito (decisão 45); outras regiões compartilham os tons base |
| Chefes e colapsados | Até 48 × 64 px |

## 8.3. Cenário

- **Abordagem:** tiles isométricos, montando a cidade inteira com peças reaproveitáveis. Primeiros cenários (M3): estrada, lanchonete e motel (decisão 32).
- **Cenário v2 (decisões 37 e 38):** o do M3 foi reprovado; o kit v2 (T-066) foi aprovado. Refeito no estilo de Project Zomboid (só referência; arte original): peças mais detalhadas e realistas, mapa maior e cheio de objetos, prédios e carros maiores em relação ao personagem (motel de 2 andares com passarela e escada, lanchonete maior); a luz fica como está.
- **Camadas:** chão, decoração do chão (sangue, sujeira, objetos), paredes, objetos sólidos e sobreposições (copas de árvores, letreiros).
- **Interiores (decisão 44):** mapas próprios, mais detalhados; por fora, prédios fechados com telhado (4.13).
- **Ordem de desenho:** objetos e personagens ordenados pela profundidade isométrica.
- **Paredes:** paredes entre o jogador e a câmera ficam transparentes para não esconder o personagem.
- **Áreas externas:** asfalto, terra, grama, cascalho, água e copas de árvores bloqueando a visão.

## 8.4. Iluminação

- Camada de escuridão sobre a cena, com a área visível do jogador, o cone da lanterna e as luzes do cenário recortados.
- Cores aditivas: luz quente da lanterna, vermelho das emergências, âmbar dos faróis, sódio dos postes.
- Normal maps opcionais (gerados no Laigter) para os sprites reagirem à direção da luz.

## 8.5. Interface

- HUD mínimo: coração e barra de vida (canto superior esquerdo) e ícone da arma com munição (canto superior direito).
- No combate: botões de ação, cor do acerto na mira (decisão 13) e intenção do infectado iluminado. No modo simplificado, também fila da rodada e HP do infectado em gomos (decisão 25).
- Objetivo atual aparece no topo quando muda e depois some.
- Dicas de tutorial em caixa curta, com textos diferentes para PC e celular.
- Fonte em pixel própria (3 × 5), sem depender de fontes externas.

## 8.6. Menus e idiomas (M7, decisões 62 e 63)

- **Título:** ASHFORD · ATO I, fundo animado por script (chuva, névoa, bairro com a igreja, relâmpago) e `musica_menu`. Botões: SALA DE TESTE, CAMPANHA, OPÇÕES, CRÉDITOS e REINICIAR SAVE (pede confirmação).
- **OPÇÕES** (no título e na pausa): volume geral, efeitos, ambiente e música; tamanho do texto (normal ou grande, vale na leitura e no HUD); idioma.
- **PAUSA** (Esc, Start ou botão MENU; 3): CONTINUAR, OPÇÕES, MENU INICIAL (avisa que a partida volta ao último save). Não abre lendo, com tela aberta ou morto.
- **CRÉDITOS:** lista simples: "marcalsantarem" (dono, sem e-mail; decisão 67, T-123), time de agentes de IA (Claude), arte e som por script, fonte própria, Godot. Os mesmos créditos curtos aparecem na página da demo (11.1).
- **FIM DO ATO I:** tela com "PROGRESSO GUARDADO PARA O ATO II"; volta ao título (4.9).
- **Idiomas:** português e inglês para UI, falas e documentos; chave faltando cai no português. No inglês, nomes de lugares (ruas, posto, bairro, igreja) são traduzidos; nomes de pessoas e o nome da cidade ficam (decisão 63). Exceção: o letreiro da igreja (arte do cenário) fica em português nas duas línguas (decisão 67).

---

# 9. Áudio

- **Gerado por script (decisão 62):** todos os sons são sintetizados em Python, determinísticos, sem bancos externos (`scripts/audio/gerar_sons.py` → `assets/audio/`, manifesto `sons.json`; `docs/arte.md`). Música discreta.
- **Barramentos:** Geral (Master), Efeitos, Ambiente, Música e UI. Volumes Geral, Efeitos, Ambiente e Música nas OPÇÕES, salvos nos ajustes (4.9). No navegador, o som só começa após o primeiro toque, clique ou tecla.
- **Ligado aos eventos (T-110):** passos por tipo de chão, tiro posicional, recarga, golpes, dano e morte, infectados, portas, itens, documentos, salvar, baú, sons de UI; ambiente por mapa; `musica_menu` no título e `musica_tensao` no combate.
- **Ambiente:** zumbido grave, chuva (só em áreas externas), vento e mata.
- **Infectados:** gemidos com volume pela distância; grito do corredor ao detectar o jogador.
- **Armas:** disparo, cápsulas caindo, recarga, clique sem munição.
- **Eventos:** portas, deslizamentos, rádio chiando, alarmes, batimento cardíaco com pouca vida.
- **Música:** só em abrigos seguros (tema calmo) e em momentos de clímax.
- Fones de ouvido recomendados: o som é parte da jogabilidade.

---

# 10. Tecnologia e produção de arte

## 10.1. Ferramentas

| Função | Ferramenta | Custo |
|---|---|---|
| Motor | Godot 4 | Grátis |
| Pixel art e animação | Aseprite compilado do código-fonte | Grátis (uso pessoal) |
| Geração de sprites | Scripts em Lua para o Aseprite | Grátis |
| Normal maps | Laigter | Grátis |
| Áudio | Sons sintetizados por script em Python (decisão 62) | Grátis |
| Controle de versão | Git + GitHub | Grátis |

## 10.2. Fluxo de arte

1. Scripts em Lua geram a base de cada personagem, tile ou objeto no Aseprite, com animações e tags.
2. O dono roda o script no Aseprite e exporta, sem retoque manual (decisão 35).
3. Exportação de folhas de sprites (PNG + JSON) para a Godot.
4. Normal maps no Laigter para as peças que recebem luz direta.

## 10.3. Estrutura na Godot

- **Mundo isométrico:** regras e colisões numa grade plana; o desenho é projetado em 2:1 (decisão 32).
- **Ordenação por profundidade** para personagens, paredes e objetos altos.
- **Regras do combate** em `src/systems/` e números em `data/`, os mesmos usados pelo simulador de equilíbrio (decisão 24).
- **Light2D + LightOccluder2D** para a lanterna e as luzes do cenário; CanvasModulate para a escuridão de base.
- **Navegação:** NavigationRegion2D ou mapa de distâncias por tiles para os infectados contornarem obstáculos.
- **Cenas reutilizáveis:** cada local (lanchonete, posto, casas) é uma cena montável em várias regiões.
- **Interiores:** mapas próprios ligados ao exterior por portas-transição com fade (decisão 44).
- **Exportação:** Windows e Linux (Steam), Web e Android/iOS.

## 10.4. Desempenho no celular

- Resolução interna baixa; tela cheia com escala fracionária (decisão 20).
- Número de luzes simultâneas limitado por tela.
- Infectados fora da área próxima ficam em modo econômico (sem perseguição nem verificação de visão).
- **M7 (T-114, `docs/tecnico.md`):** o mapa das ruas desenha só as peças perto da tela, em blocos e atlas; no navegador de teste caiu de ~374 para ~165 chamadas de desenho e ficou no nível de um mapa pequeno. Não conferido em celular real.
- **PWA:** instalável pelo navegador (Android e iPhone), tela cheia e paisagem, abre sem rede depois da 1ª carga e troca para o build novo na abertura, nunca no meio da partida.
- **Toque (T-114):** botões revisados (tamanho, posição, área segura), sem gesto que vaze para a ação errada.

---

# 11. Monetização

- **Ato I gratuito** como demo em todas as plataformas (navegador, Steam e celular).
- **Jogo completo pago**, com compra única. Preço a definir.
- Sem anúncios e sem compras dentro do jogo.

## 11.1. Demo do Ato I — v1.0.0 (M8, decisões 67 a 70)

- **Publicação:** no site atual do Netlify; produção sai da `main` (`halden-game.netlify.app`), a `dev` publica no alias `dev--` (`docs/tecnico.md`). Sem playtest antes de publicar (decisão 67).
- **Endereços:** `/` = página de apresentação estática; `/jogar/` = o jogo (export Godot); `/midia/` = capturas, GIF e trailer.
- **PWA:** continua instalável (10.4). O app instalado abre direto em `/jogar/`, sem passar pela página; quem instalou quando o jogo ficava na raiz segue com o mesmo app, saves e ajustes (`docs/tecnico.md`, T-128).
- **Página (T-127, T-128):** PT e EN (padrão pelo idioma do navegador; escolha guardada e passada ao jogo, que a usa se não houver idioma salvo nas OPÇÕES). Conteúdo: título ASHFORD, frase de efeito, selo "Demo gratuita do Ato I", GIF, capturas, trailer, descrição, destaques, controles (PC e toque), aviso de conteúdo, créditos e botão JOGAR. Estilo do jogo (escuro, fonte pixel, vermelho), sem frameworks nem CDN; celular em retrato e paisagem. Textos em `docs/divulgacao/textos_pagina.json`.
- **Aviso de idade (decisão 68):** "Terror, violência e sangue. Recomendado para maiores de 16 anos." (EN: "Horror, violence and blood. Recommended for ages 16 and up.").
- **Material (decisões 69 e 70; `docs/divulgacao/LEIAME.md`):** 8 capturas 1920×1080 (a luta em PT e EN), GIF de 3,8 s da lanterna com um infectado, trailer de 42 s em PT e EN gravado do jogo, com capa. Tudo do jogo de verdade, quadro ampliado sem filtro.
- **Créditos:** "marcalsantarem", sem e-mail (decisão 67).
- **Limpeza técnica (T-124):** o dado da pistola passou a dizer viatura (`"police_car"`); o aviso de memória vazada nos testes foi investigado e não se reproduz (`docs/tecnico.md`).

---

# 12. Cronograma (1 pessoa)

| Mês | Fase | Entrega |
|---|---|---|
| 1 | Base técnica | Projeto na Godot com movimento, lanterna, luz, som e um infectado |
| 2 | Arte base | Scripts de sprites, tileset da lanchonete/motel e da floresta, protagonista e infectado comum |
| 3 | Ato I parte 1 | Estrada, lanchonete, motel e floresta jogáveis |
| 4 | Ato I parte 2 | Posto, primeiras ruas e abrigo; combate completo |
| 5 | Polimento do Ato I | Celular, áudio, menus, salvamento e playtests (M7 feito, sem playtest guiado; decisão 62) |
| 6 | Lançamento da demo | Ato I gratuito publicado no navegador (Netlify, demo v1.0.0, M8; 11.1); itch.io e Steam depois |
| 7 em diante | Atos II a V | Um ato a cada 1 a 2 meses, conforme o retorno da demo |

---

# 13. Riscos

| Risco | Impacto | Mitigação |
|---|---|---|
| Escopo grande (5 atos, cidade semiaberta) | Atraso ou abandono | Lançar o Ato I primeiro e medir interesse |
| Volume de arte para uma pessoa | Atraso | Geração por scripts, reaproveitamento de tiles, variações por paleta |
| Controles de toque | Experiência ruim no celular | Ajuda de mira, joysticks flutuantes, testes cedo |
| Desempenho da iluminação no celular | Queda de quadros | Limitar luzes e resolução interna |
| Ritmo lento do prólogo (cerca de 22 min sem inimigos) | Jogador desiste | Testar versão curta; manter estranheza constante e documentos interessantes |
| Combate por turnos lento ou burocrático | Perde a tensão | Poucas ações, rodadas rápidas, modo simplificado como alternativa, simulador de equilíbrio |
| Arte isométrica feita por uma pessoa | Atraso | Guias, modelos e importação pelos agentes; reaproveitamento de tiles |

---

# 14. Pendências

- [ ] Duração do prólogo sem inimigos depois do primeiro playtest.
- [ ] Animais infectados (cães) entram no jogo?
- [ ] Preço do jogo completo.
- [ ] Nome definitivo do jogo.
- [ ] Aparência do estágio 3 (colapsados).
- [ ] Momento e local do primeiro encontro com Sarah (Ato II).
- [ ] Aprovação final do combate: refino do clássico e do simplificado (decisões 11 e 26).
- [ ] Números de rifle, metralhadora e magnum (decisão 28).
- [x] Rebalancear a munição do Ato I (decisão 31): resolvida pelas decisões 61 e 65.
- [x] Tela final do Ato I provisória ("CONTINUA..."): resolvida na T-112, tela "FIM DO ATO I" com save mantido.
- [x] Fala `igreja_ver` sem uso no mapa (M6): resolvida na T-117, abre a fala de entrada da igreja.
- [ ] Corredor fica para o Ato II (decisão 56); infectado agachado sem ato definido.
- [x] Animação própria de agachar: feita na T-116 e aprovada (decisão 64).
- [x] "Fôlego" no doc de combate: limpo na T-117 (decisão 39).
- [x] `supply_act1.weapons.pistol` em `data/combate_ato1.json` dizia `"station"`: resolvida na T-124, agora `"police_car"` (viatura das ruas, decisão 52).
- [ ] Aviso "ObjectDB instances were leaked" nos testes (T-124): não reproduzido; fica a regra de liberar o que o teste cria e o roteiro de diagnóstico em `docs/tecnico.md`, caso volte.
- [ ] Checagem da página da demo (`scripts/check_pagina.js`, Playwright) fica fora do CI: o CI atual não tem Node com Playwright e pula com aviso; roda só no build local.
- [ ] Aprendizado "Empurrão com o ombro" passa a +1 rodada (o comum já fica 2, decisão 65); ainda não existe no jogo.
- [ ] Celular (T-114, M8): desempenho, app instalado no iPhone e página da demo ainda não conferidos em aparelho real.
- [ ] Mapa de região encontrado no cenário e marcas de portas trancadas e objetivos (4.10).
