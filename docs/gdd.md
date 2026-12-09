# ASHFORD
## Game Design Document (GDD)
**Versão:** 1.0 — 08/12/2026  
**Status:** Pré-produção  
**Documento irmão:** `roteiro.md` (história, lore e personagens)

---

# 1. Visão geral

## 1.1. Resumo

Ashford é um survival horror visto de cima, em pixel art com perspectiva 3/4. Uma pessoa comum fica presa numa cidade isolada por deslizamentos e tomada por moradores infectados por um tratamento experimental. O jogador explora uma cidade semiaberta, sobrevive com recursos limitados e descobre, por documentos e encontros, o que a empresa Halden escondeu.

## 1.2. Ficha

| Item | Definição |
|---|---|
| Gênero | Survival horror top-down, campanha semiaberta |
| Câmera | Visão de cima em 3/4, próxima do personagem |
| Referências | Resident Evil 1 a 3, Silent Hill, Darkwood |
| Plataformas | PC (Steam), navegador, celular (modo paisagem) |
| Motor | Godot 4 |
| Equipe | 1 pessoa |
| Prazo | 6 a 12 meses para a primeira versão jogável |
| Primeira versão | Ato I completo (cerca de 40 minutos) |
| Modelo | Ato I gratuito como demo; jogo completo pago |

## 1.3. Pilares de gameplay

1. **Luz é segurança.** A lanterna e as poucas luzes da cidade definem o que o jogador vê. O escuro esconde ameaças.
2. **Som é risco e informação.** Tiros e corridas fazem barulho e atraem infectados. Os infectados também fazem barulho, e as ondas de som revelam onde estão no escuro.
3. **Uma pessoa comum.** Sem armas corpo a corpo e sem habilidades especiais. O jogador depende de armas de fogo encontradas, de recursos limitados e de evitar confrontos.
4. **Cidade que se abre.** O mapa é interligado, com atalhos e áreas bloqueadas que se abrem com ferramentas e chaves.
5. **O terror cresce com o tempo.** Dias mais calmos para explorar, noites mais perigosas.

---

# 2. Loop de jogo

**Loop principal (minutos):** explorar um local → encontrar recursos, documentos e caminhos → decidir entre enfrentar, contornar ou fugir dos infectados → chegar a um abrigo seguro.

**Loop de progressão (horas):** encontrar uma ferramenta ou chave → abrir uma nova região ou atalho → descobrir parte da história → avançar para a próxima rota de saída.

---

# 3. Controles

| Ação | PC | Celular |
|---|---|---|
| Andar | WASD ou setas | Joystick esquerdo |
| Correr | Shift | Joystick esquerdo até a borda |
| Mirar | Mouse | Joystick direito (com leve ajuda de mira) |
| Atirar | Clique esquerdo | Empurrar o joystick direito além da metade |
| Empurrar (sem arma) | Clique esquerdo | Joystick direito |
| Interagir | E, Espaço ou Enter | Botão USAR (acende quando há algo por perto) |
| Recarregar | R | Botão RECAR. |
| Trocar arma | 1, 2 ou roda do mouse | Botão ARMA |
| Lanterna | F | Botão LUZ |
| Curar | Q | Botão CURA |
| Mapa | M ou Tab | Botão MAPA |
| Pausa | Esc ou P | Botão II |

No celular, o jogo pede para girar o aparelho e entra em tela cheia. Os joysticks aparecem onde o polegar toca.

---

# 4. Mecânicas

## 4.1. Movimento e fôlego

- Andar: 72 px/s. Correr: 114 px/s.
- Correr gasta fôlego (4 tracinhos no HUD) e faz barulho a cada passo.
- Com o fôlego zerado, o personagem fica cansado e não corre até recuperar 35%.

## 4.2. Lanterna e luz

- A lanterna ilumina em cone (cerca de 210 px) e é bloqueada por paredes e árvores. Ilumina também a face das paredes à frente.
- O cômodo onde o jogador está fica visível na penumbra, mas só o que está na linha de visão.
- Fontes de luz do cenário: lâmpadas (algumas piscando), luzes de emergência, postes, faróis de carros.
- Desligar a lanterna reduz a distância em que os infectados percebem o jogador. É a base da furtividade.

## 4.3. Som e ondas

- Ruídos geram ondas brancas visíveis na tela.
- Tiro: raio de cerca de 200 px. Corrida: cerca de 85 px. Portas e eventos: variável.
- Infectados dentro do raio (ou com linha de visão até a origem) ficam alertas e vão até o som.
- Infectados também emitem gemidos periódicos. Quando gemem, aparecem como silhueta escura com olhos vermelhos, mesmo fora da luz.

## 4.4. Furtividade

- Infectados percebem o jogador por: luz da lanterna apontada para eles, proximidade (cerca de 64 px com lanterna ligada, 36 px desligada) e barulho.
- Andar devagar e com a lanterna desligada permite passar por infectados distraídos.
- Infectados alertas perseguem por um tempo e depois voltam a vagar se perderem o jogador.

## 4.5. Combate

- **Só armas de fogo.** Sem armas corpo a corpo, por escolha de narrativa (pessoa comum) e de escopo (menos animação).
- **Empurrão:** sempre disponível sem arma. Afasta e atordoa um infectado por cerca de 0,75 s, sem causar dano. Ferramenta de fuga.
- Tiros têm dispersão leve, recuo de câmera e empurram o alvo para trás.
- Recarga manual (ou automática quando o pente zera), com tempo de espera.
- Munição suficiente para enfrentar a maioria dos inimigos, mas não todos. Fugir deve ser uma opção válida.

## 4.6. Vida e cura

- Vida de 100. Abaixo de 35, batimento cardíaco e bordas da tela escurecidas.
- Ser atingido causa dano, empurra o jogador e dá invencibilidade breve.
- Curativo: +35. Kit médico: +75.
- Não há barra de infecção. Contágio do protagonista é apenas evento de roteiro (ver `roteiro.md`, seção 4.3).

## 4.7. Ferramentas e chaves

- **Pé de cabra:** força portas emperradas, cadeados e tábuas. Abre atalhos e áreas opcionais. Não é arma.
- **Chaves e itens de missão:** chaves, cartões, fusíveis. Ficam num espaço separado do inventário.
- Portas trancadas aparecem em vermelho no mapa.

## 4.8. Inventário

- Espaço limitado para armas, munição e cura (6 espaços no início, expansível).
- Documentos e itens de missão não ocupam espaço.
- Baú compartilhado nos abrigos seguros.

## 4.9. Salvamento

- **Abrigos seguros:** salvamento manual (a cama do motel é o primeiro).
- **Checkpoints automáticos:** antes de eventos importantes e ao trocar de região. Pensado para sessões curtas no celular.
- Ao morrer: continuar do último checkpoint ou recomeçar.

## 4.10. Mapa

- Cada região tem um mapa que precisa ser encontrado (placas, plantas de evacuação, mapas turísticos).
- Áreas visitadas são reveladas. Portas trancadas e objetivos ficam marcados.

## 4.11. Documentos

- Bilhetes, prontuários, recortes de jornal, gravações e mensagens de rádio.
- Abrem numa tela de leitura com contador ("Documento 3 de 8").
- São a principal fonte da história e devem contar histórias menores dos moradores, não só a conspiração.

## 4.12. Dia e noite

- O período do dia é definido pelo roteiro de cada trecho, não por um relógio contínuo.
- **Dia:** menos infectados nas ruas, mais lentos e menos atentos. Luz ambiente mais alta.
- **Noite:** mais infectados, alcance de percepção maior, luz ambiente baixa.

---

# 5. Inimigos

Os infectados são pessoas vivas (ver `roteiro.md`, seção 4). Mantêm aparência humana, com roupas do cotidiano, uniformes e roupas de hospital.

| Inimigo | Estágio | Comportamento | Vida (tiros de revólver) | Aparece |
|---|---|---|---|---|
| Infectado em incubação | 1 | Fala, pede ajuda, ataca de repente. Só em cenas de roteiro. | 2 | Ato I (posto) |
| Infectado comum | 2 | Lento, vaga, reage muito ao som. Alerta, acelera. | 3 | Ato I |
| Infectado agachado | 2 | Comendo ou parado; percebe menos, ataca quando incomodado. | 3 | Ato I |
| Corredor | 2 | Parado até ouvir algo, então corre muito e grita. | 2 | Ato I (fim) |
| Colapsado | 3 | Espasmos, movimento imprevisível, muita resistência. | 10+ | Atos III a V |

Variações de roupa e cor a partir de um mesmo corpo aumentam a variedade sem novas animações.

---

# 6. Armas e itens

| Item | Onde aparece primeiro | Capacidade | Função |
|---|---|---|---|
| Revólver | Posto de gasolina (Ato I) | 6 | Primeira arma; dano médio, recarga lenta |
| Pistola | Ato II (delegacia) | 12 | Arma padrão; rápida |
| Escopeta | Ato II ou III | 6 | Curta distância, empurra inimigos |
| Rifle | Ato IV | 5 | Longa distância, atravessa alvos |
| Sinalizador | Ato II | 1 | Luz forte que afasta infectados por alguns segundos |
| Curativo | Desde o Ato I | — | +35 de vida |
| Kit médico | Desde o Ato I | — | +75 de vida |
| Lanterna | Lanchonete (Ato I) | — | Luz; sem bateria limitada |
| Pé de cabra | Floresta (Ato I) | — | Ferramenta para forçar passagens |

---

# 7. Level design do Ato I

Duração estimada: 40 minutos. O Ato I vai das 3h da madrugada ao anoitecer do primeiro dia.

| Trecho | Hora no jogo | Tempo de jogo | O que acontece | Mecânica ensinada | Inimigos |
|---|---|---|---|---|---|
| Estrada e parada | 3h | 0–3 min | Deslizamento na estrada, lanchonete e motel escuros, dois carros abandonados | Andar, interagir | Nenhum |
| Carros | 3h | 3–4 min | Lanterna no porta-luvas de um dos carros | Lanterna | Nenhum |
| Lanchonete e motel | 3h | 4–8 min | Telefone mudo, sinais de fuga, rádio chiando. Ele dorme no motel | Documentos, salvar | Nenhum |
| Manhã | 12h | 8–10 min | Acorda, neblina, placa da trilha de serviço | — | Nenhum |
| Floresta | 12h–15h | 10–18 min | Madeireira, cervo morto, cerca da Halden, sons na mata | Ondas de som | Nenhum visível |
| Casa de manutenção | — | 15–17 min | Pé de cabra, bilhete de madeireiro | Ferramentas | Nenhum |
| Deslizamento | — | 18 min | Terreno cede atrás dele; precisa correr | Correr e fôlego | Nenhum |
| Estrada de serviço | 15h | 18–22 min | Portões da Halden abertos, entrada da cidade | — | 1 ao longe |
| Posto de gasolina | 15h–17h | 22–30 min | Homem ferido ataca; revólver no caixa; rádio oficial | Empurrão, atirar, recarregar, barulho do tiro | 1 em incubação, 2 comuns |
| Primeiras ruas | 17h–19h | 30–40 min | A luz cai, infectados mais ativos, documentos sobre a água | Furtividade, mapa da região | 4 a 6 comuns, 1 corredor |
| Abrigo | 19h | 40 min | Primeira noite em Ashford (local a definir) | Abrigo seguro, baú | — |

**Recursos no Ato I:** revólver com 6 balas carregadas e cerca de 30 de reserva espalhadas; 3 curativos; 1 kit médico; cerca de 8 documentos.

**Curva de tensão:** calma e solidão até o minuto 18 (deslizamento) → primeiro susto real no posto (minuto 25) → subida constante nas ruas ao anoitecer → alívio no abrigo.

---

# 8. Direção de arte

## 8.1. Estilo

- Pixel art com visão de cima em 3/4: chão visto de cima e paredes com a face frontal visível.
- Atmosfera fria e úmida: chuva, neblina e sujeira. Vermelho reservado para sangue e olhos dos infectados.
- A imagem de referência original define o tom: câmera próxima, interiores sujos e iluminação pela lanterna.

## 8.2. Especificações

| Elemento | Especificação |
|---|---|
| Resolução interna | 216 px de altura; largura acompanha a tela (mínimo 320 px), sem faixas; ampliada sem suavização, escala fracionária (decisão 20) |
| Tiles | 16 × 16 px |
| Personagens | 32 × 48 px (decisão 18); 4 direções (esquerda espelhada da direita); 4 quadros de caminhada |
| Braço com arma | Desenhado à parte, acompanha a mira em qualquer ângulo |
| Paleta | Cerca de 32 cores por região, compartilhando tons base |
| Chefes e colapsados | Até 48 × 64 px |

## 8.3. Cenário

- **Abordagem:** tiles 2D em 3/4, simulando profundidade. Permite montar a cidade inteira com peças reaproveitáveis.
- **Camadas:** chão, decoração do chão (sangue, sujeira, objetos), paredes, objetos sólidos e sobreposições (copas de árvores, letreiros).
- **Ordem de desenho:** objetos e personagens ordenados pela posição vertical (Y-sort).
- **Paredes:** tiles de topo escuros; tiles de face com escorridos, manchas e rodapé.
- **Áreas externas:** asfalto, terra, grama, cascalho, água e copas de árvores bloqueando a visão.

## 8.4. Iluminação

- Camada de escuridão sobre a cena, com a área visível do jogador, o cone da lanterna e as luzes do cenário recortados.
- Cores aditivas: luz quente da lanterna, vermelho das emergências, âmbar dos faróis, sódio dos postes.
- Normal maps opcionais (gerados no Laigter) para os sprites reagirem à direção da luz.

## 8.5. Interface

- HUD mínimo: coração e barra de vida, tracinhos de fôlego (canto superior esquerdo) e ícone da arma com munição (canto superior direito).
- Objetivo atual aparece no topo quando muda e depois some.
- Dicas de tutorial em caixa curta, com textos diferentes para PC e celular.
- Fonte em pixel própria (3 × 5), sem depender de fontes externas.

---

# 9. Áudio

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
| Áudio | Sons sintetizados + bancos CC0 (Freesound) | Grátis |
| Controle de versão | Git + GitHub | Grátis |

## 10.2. Fluxo de arte

1. Scripts em Lua geram a base de cada personagem, tile ou objeto no Aseprite, com animações e tags.
2. Retoque manual no Aseprite das peças mais visíveis.
3. Exportação de folhas de sprites (PNG + JSON) para a Godot.
4. Normal maps no Laigter para as peças que recebem luz direta.

## 10.3. Estrutura na Godot

- **TileMap** com camadas para chão, paredes e objetos; colisões e oclusores de luz definidos no próprio tileset.
- **Y-sort** para personagens e objetos altos.
- **Light2D + LightOccluder2D** para a lanterna e as luzes do cenário; CanvasModulate para a escuridão de base.
- **Navegação:** NavigationRegion2D ou mapa de distâncias por tiles para os infectados contornarem obstáculos.
- **Cenas reutilizáveis:** cada local (lanchonete, posto, casas) é uma cena montável em várias regiões.
- **Exportação:** Windows e Linux (Steam), Web e Android/iOS.

## 10.4. Desempenho no celular

- Resolução interna baixa; tela cheia com escala fracionária (decisão 20).
- Número de luzes simultâneas limitado por tela.
- Infectados fora da área próxima ficam em modo econômico (sem perseguição nem verificação de visão).

---

# 11. Monetização

- **Ato I gratuito** como demo em todas as plataformas (navegador, Steam e celular).
- **Jogo completo pago**, com compra única. Preço a definir.
- Sem anúncios e sem compras dentro do jogo.

---

# 12. Cronograma (1 pessoa)

| Mês | Fase | Entrega |
|---|---|---|
| 1 | Base técnica | Projeto na Godot com movimento, lanterna, luz, som e um infectado |
| 2 | Arte base | Scripts de sprites, tileset da lanchonete/motel e da floresta, protagonista e infectado comum |
| 3 | Ato I parte 1 | Estrada, lanchonete, motel e floresta jogáveis |
| 4 | Ato I parte 2 | Posto, primeiras ruas e abrigo; combate completo |
| 5 | Polimento do Ato I | Celular, áudio, menus, salvamento e playtests |
| 6 | Lançamento da demo | Ato I gratuito publicado no itch.io e na Steam |
| 7 em diante | Atos II a V | Um ato a cada 1 a 2 meses, conforme o retorno da demo |

---

# 13. Riscos

| Risco | Impacto | Mitigação |
|---|---|---|
| Escopo grande (5 atos, cidade semiaberta) | Atraso ou abandono | Lançar o Ato I primeiro e medir interesse |
| Volume de arte para uma pessoa | Atraso | Geração por scripts, reaproveitamento de tiles, variações por paleta |
| Controles de toque | Experiência ruim no celular | Ajuda de mira, joysticks flutuantes, testes cedo |
| Desempenho da iluminação no celular | Queda de quadros | Limitar luzes e resolução interna |
| Ritmo lento do prólogo (18 min sem inimigos) | Jogador desiste | Testar versão curta; manter estranheza constante e documentos interessantes |

---

# 14. Pendências

- [ ] Abrigo do fim do Ato I (escola, igreja ou casa barricada).
- [ ] Duração do prólogo sem inimigos depois do primeiro playtest.
- [ ] Animais infectados (cães) entram no jogo?
- [ ] Preço do jogo completo.
- [ ] Nome definitivo do jogo.
- [ ] Aparência do estágio 3 (colapsados).
- [ ] Momento e local do primeiro encontro com Sarah (Ato II).
- [ ] Tamanho final do inventário e se há melhorias de espaço.
