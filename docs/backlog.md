# Backlog

| Id | Descrição | Marco | Agente | Estado |
|---|---|---|---|---|
| T-001 | Proposta do sistema de combate por turnos (decisão 10) (tam. P) | Pré-produção | AG04 | feita |
| T-002 | Projeto Godot base: instalação, estrutura, testes sem tela, export web, CI + Netlify (tam. M) | M1 | AG07 | feita |
| T-003 | Regras do combate por turnos em GDScript puro, dados do Ato I e testes (tam. M; depois da T-002) | M1 | AG04 | feita |
| T-004 | Sala de teste: movimento, fôlego, lanterna e luz, ondas de som, infectados (comum e corredor), gatilho do modo turno (tam. M; depois da T-002) | M1 | AG01 | feita |
| T-005 | Interface do combate e controles PC + toque: botões contextuais, anéis de distância, mira em 3 cores, HUD (tam. M; depois da T-003 e T-004) | M1 | AG02 | feita |
| T-011 | Pedidos da UI à partida: `intent_for(e)` no TurnController, escolha do item, aviso de algo para interagir perto, mira vinda da UI no Player; tiro pelo joystick direito e toque no infectado na exploração (tam. P) | M1 | AG01 | feita |
| T-012 | Sprites 32×48 do protagonista e do infectado no protótipo (tam. P) | M1 | AG01 | feita |
| T-014 | QA A1: tela com faixas pretas ao girar o celular de retrato para paisagem (display.gd) (tam. P) | M1 | AG07 | feita |
| T-015 | QA A2, A3, A5: fugir vira emboscada logo depois; infectados empilhados a 24 px; protagonista de pé ao morrer (tam. P) | M1 | AG01 + AG04 | feita |
| T-016 | QA A4 e fonte: 1º clique para focar a página atira; "M" da fonte 3×5 parece "N" (tam. P) | M1 | AG02 | feita |
| T-019 | Protagonista e infectado usando as 3 direções (frente, costas, perfil) no jogo (tam. P) | M1 | AG01 | feita |
| T-020 | Iluminação legível: luz ambiente, luz no protagonista, lanterna mais forte (feedback do dono) (tam. P) | M1 | AG01 | feita |
| T-021 | Tela cheia no celular deitado, sem faixas pretas (pedido do dono) (tam. P) | M1 | AG07 | feita |
| T-032 | Proposta de combate simplificado (feedback do dono: combate confuso) (tam. P) | M1 | AG04 | feita |
| T-033 | Protótipo do combate simplificado com alternância para comparar (tam. M; depois da T-032) | M1 | AG01 + AG02 | feita (aguarda comparação do dono) |
| T-034 | Recarga automática ao atirar com tambor vazio; lanterna sai da mão (pedido do dono) (tam. P) | M1 | AG01 | feita |
| T-035 | Combate começa mais longe (~180 px) e câmera mais afastada (zoom ~0.8) (pedido do dono) (tam. P) | M1 | AG01 + AG04 | feita |
| T-036 | Aviso "RECARREGANDO" na recarga automática (tam. P) | M1 | AG02 | feita |
| T-038 | Validação final do M1 (fechamento do marco) (tam. P; última) | M1 | AG03 | feita (passa com ressalvas, docs/qa/qa-M1.md) |
| T-006 | Validação do protótipo e roteiro de teste para o dono (tam. P; última, depois da T-012) | M1 | AG03 | feita (passa com ressalvas, docs/qa/qa-M1.md) |

## M2 — Combate completo (v0.2.0)
| T-022 | Regras e dados: cura por itens (curativo +35, kit +75) dentro e fora do turno, com testes (tam. P) | M2 | AG04 | feita |
| T-023 | Regras e dados: corpo a corpo com faca e pé de cabra (alcance, dano, ruído), com testes (tam. M) | M2 | AG04 | feita |
| T-024 | Checkpoint automático: salvar estado ao trocar de região e antes de eventos; ao morrer, voltar a ele (tam. M) | M2 | AG01 | feita |
| T-025 | Infectados contornam paredes (navegação na exploração e no turno) (tam. M) | M2 | AG01 | feita |
| T-026 | Interface: cura, troca de arma corpo a corpo e tela de morte com "continuar do checkpoint" (tam. M; depois da T-022, T-023 e T-024) | M2 | AG02 | feita |
| T-027 | Simulador de equilíbrio sem tela: roda muitos encontros e gera relatório (chance de vitória, munição e vida gastas) (tam. M; depois da T-022 e T-023) | M2 | AG04 | feita |
| T-028 | Ajustes do protótipo: no combate clássico, a faca/pé de cabra não mostram RECAR. (tam. P) | M2 | AG02 | feita |
| T-039 | QA F1: erro no console ao reiniciar com Enter após a morte (`game_ui.gd:519-521`) (tam. P) | M2 | AG02 | feita |
| T-040 | QA F2: com gatilho a 180 px e zoom 0.8, infectado vindo de cima/baixo começa fora da tela; linha de ajuda cobre o sprite (tam. P) | M2 | AG01 + AG02 | feita |
| T-041 | Botão REINICIAR a sala no lugar do MODO (pedido do dono) (tam. P) | M2 | AG02 | feita |
| T-042 | Metas de equilíbrio por arma (dano, golpes para derrubar, rodadas contra 1 e 2, vida perdida) e simulador por arma; pé de cabra fraco que empurra, faca forte que expõe (decisões 28 e 29) (tam. P) | M2 | AG04 | feita |
| T-043 | Revólver vira pistola; faca sai do Ato I (começa sem arma; pé de cabra e pistola no Ato I); dados, código e textos (decisão 28) (tam. P) | M2 | AG04 + AG02 | feita |
| T-044 | HUD sem arma: ícone vazio/"SEM ARMA" em vez do ícone da faca (tam. P) | M2 | AG02 | feita |
| T-045 | Teste isométrico: sala de teste iso gerada por código, projeção, profundidade, paredes transparentes, câmera e luz (decisão 30) (tam. M) | M2 | AG07 | feita |
| T-046 | Teste isométrico: sprites do protagonista e do infectado em 8 direções gerados por código (tam. M) | M2 | AG08 | feita |
| T-047 | Menu inicial 2D/Isométrico; REINICIAR volta ao menu (tam. P) | M2 | AG02 | feita |
| T-048 | Teste isométrico: personagens em 8 direções, controle em relação à tela, lanterna e combate projetados (tam. M; depois da T-045 e T-046) | M2 | AG01 | feita |
| T-029 | GDD atualizado com o combate híbrido, cura, corpo a corpo, checkpoint, armas (decisões 28/29/31) e visão isométrica (decisão 32) (tam. P) | M2 | AG04 | feita |
| T-030 | Validação do M2 e roteiro de teste para o dono (tam. P; última) | M2 | AG03 | feita |

## M3 — Arte base isométrica (v0.3.0)
| T-049 | Guia de arte iso para o dono: tamanhos, 5 direções + espelho, tags, paleta, luz; modelos (PNG/Aseprite) de protagonista e infectado (tam. P) | M3 | AG08 | feita (aguarda respostas do dono) |
| T-050 | Esteira iso: importar folhas do Aseprite (personagens em 8 direções) e tiles/objetos iso do dono, com troca automática do provisório gerado por código (tam. M) | M3 | AG07 | feita |
| T-051 | Kit de tiles iso de estrada, lanchonete e motel: lista de peças, modelos e provisórios por código (tam. M) | M3 | AG08 | feita (aguarda respostas do dono) |
| T-052 | Cena CAMPANHA (`src/core/campanha.tscn`): layout de estrada, lanchonete e motel por dados com os tiles do kit (provisórios até a arte do dono) (tam. M; depois da T-055) | M3 | AG07 | feita |
| T-055 | Fim da visão 2D; menu SALA DE TESTE / CAMPANHA (decisão 34) (tam. M) | M3 | AG07 | feita |
| T-053 | Arte final dos personagens por script: melhorar o desenho e gerar todas as animações (protagonista e infectado) nos modelos `.lua`, prontos para o dono só exportar (decisão 35) (tam. M) | M3 | AG08 | feita |
| T-056 | Ligar as animações iso (protagonista e infectado) no jogo (tam. M) | M3 | AG01 | feita |
| T-054 | Validação do M3 e roteiro de teste para o dono (tam. P; última) | M3 | AG03 | feita |

| T-065 | Correções da validação do M3: morte escondida (H1), fundo cinza (H2), GDD (H5) e ressalvas baixas (tam. P) | M3 | AG01 + AG02 + AG04 | feita |
| T-066 | Kit de cenário v2 por script: peças detalhadas e realistas, escala maior, muitos objetos (decisão 37) (tam. G) | M3 | AG08 | feita |
| T-067 | CAMPANHA v2: mapa maior e cheio com o kit v2, motel de 2 andares, lanchonete, estrada com deslizamento (decisão 37) (tam. M; depois da T-066) | M3 | AG07 | feita |
| T-068 | Remover a mecânica de fôlego: exploração, combate, HUD, save, dados, testes e GDD (decisão 39) (tam. M) | M3 | AG01 | feita |

## M4 — Prólogo e floresta (v0.4.0)
| T-057 | Textos do prólogo: abertura, falas do protagonista e 3 a 4 documentos, a partir do roteiro (decisão 36) (tam. P) | M4 | AG06 | feita |
| T-058 | Interação: chegar perto e apertar o botão (porta-luvas, telefone, rádio, cama, documentos), no PC e no toque (tam. M) | M4 | AG01 | feita |
| T-059 | Caixa de diálogo com retrato e tela de leitura de documentos com contador (tam. M) | M4 | AG02 | feita |
| T-060 | Retrato do protagonista e objetos de interação por script (tam. P) | M4 | AG08 | feita |
| T-061 | Itens: lanterna no porta-luvas; começa sem lanterna e sem arma (tam. P) | M4 | AG01 | feita |
| T-062 | Abertura em tela curta; dormir na cama: save manual, fade, "12h", mapa de dia com neblina e placa da trilha liberada (tam. M) | M4 | AG01 + AG07 | feita |
| T-063 | Montar o prólogo na CAMPANHA: posição dos objetos, documentos e gatilhos (tam. M; depois da T-057 a T-062) | M4 | AG07 | feita |
| T-064 | Validação do M4 e roteiro de teste para o dono (tam. P; última) | M4 | AG03 | cancelada (decisão 42; validação única na T-074) |
| T-069 | Textos da floresta: falas, 2 a 3 documentos, placas (cerca da Halden, estrada de serviço), a partir do roteiro 7.3 (decisão 41) (tam. P) | M4 | AG06 | feita |
| T-070 | Kit da floresta por script: mata densa, trilha de terra, madeireira (máquinas, toras, marcas de pneu), cervo morto, cerca e placa da Halden, casa de manutenção, portão com cadeado, estrada de serviço com portões, terra soterrada (tam. G) | M4 | AG08 | feita |
| T-071 | Pé de cabra: pegar na casa de manutenção e forçar passagens (cadeado/portão) com interação; vira arma corpo a corpo (GDD 4.7) (tam. M) | M4 | AG01 | feita |
| T-072 | Troca de mapa: a trilha carrega a floresta sem tela de fim; save por mapa; mapa `data/mundo/floresta.json` com o kit (tam. M; depois da T-070) | M4 | AG07 | feita |
| T-073 | Eventos da floresta: sons sem origem (anéis de som), deslizamento como cena (tremor, fade, trilha soterrada atrás), chegada à estrada de serviço = fim do M4 (tam. M; depois da T-072) | M4 | AG01 | feita |
| T-075 | Tela de documento lê os textos do mapa atual (floresta_pt_BR.json), não só os do prólogo; contador por campanha (tam. P) | M4 | AG02 | feita |
| T-076 | Floresta com as peças reais da T-070: rodar `scripts/mundo/gerar_floresta.py`, conferir nomes e capturas (tam. P) | M4 | AG07 | feita |
| T-077 | Mapas internos: porta como transição (fade, mapa do interior, volta para a frente da porta), save por mapa, prédios fechados por fora (decisão 44) (tam. M) | M4 | AG07 | feita |
| T-078 | Kit de interiores por script: lanchonete (salão, cozinha, banheiros, depósito), motel (recepção, corredor, quartos com banheiro) e casa de manutenção, bem detalhados (tam. G) | M4 | AG08 | feita |
| T-079 | Montar os interiores (lanchonete, motel único, casa de manutenção) e mover as interações para dentro; exteriores com portas-transição (tam. M; depois da T-077 e T-078) | M4 | AG07 | feita |
| T-074 | Validação do M4 (prólogo e floresta) e roteiro de teste para o dono (tam. P; última) | M4 | AG03 | feita |
| T-080 | Correções da validação do M4: deriva no toque após porta (I1), monte do deslizamento visível (I2), "º" na fonte (I3), dica sobre o documento (I4), fala da bancada vazia (I5), HUD 0 0 sem itens (I6) (tam. P) | M4 | AG02 + AG07 + AG08 | feita |
| T-081 | Proposta do protagonista: nome, passado e motivo da viagem; registrar decisões 46–48 no glossário (tam. P) | M4 | AG06 | feita |

## M5 — Posto (v0.5.0)
| T-082 | Protagonista Jonah Kerr (decisão 49): oficializar em `docs/narrativa.md`, propor o ajuste no roteiro 6 e citar a Nora nas falas do prólogo (telefone, cama, acordar) (tam. P) | M5 | AG06 | feita |
| T-083 | Textos do M5: entrada de Ashford, posto, falas do homem ferido (1–2 linhas), rádio oficial interrompido, 2–3 documentos; ajustar roteiro 7.4 (sem arma no posto) (decisão 50) (tam. P) | M5 | AG06 | feita |
| T-084 | Arte do M5 por script: kit da entrada de Ashford (carros abandonados, malas, barreiras, placas) e do posto (bombas, cobertura, loja e sala do gerente por dentro), e o sprite do homem ferido em estágio 1 com animações (tam. G) | M5 | AG08 | feita |
| T-085 | Infectado em incubação: fala, ataque de repente, combate por turnos com empurrar/pé de cabra/fugir; derrota = morte e checkpoint (tam. M) | M5 | AG01 | feita |
| T-086 | Mapas do M5: entrada de Ashford com o posto, interiores da loja e da sala do gerente, ligação vinda da floresta, rádio oficial e saída para as ruas (fim provisório) (tam. M) | M5 | AG07 | feita |
| T-087 | GDD: posto sem arma de fogo, recursos do Ato I, interiores em mapas, M4+M5 e decisões 39–50 (tam. P) | M5 | AG04 | feita |
| T-089 | Ajustes do M5: tela de fim provisória com texto certo (não "FIM DO PRÓLOGO"), placas do posto ligadas e animação parada em pé do homem ferido (tam. P) | M5 | AG00 + AG07 + AG08 | feita |
| T-088 | Validação do M5 e roteiro de teste para o dono (tam. P; última) | M5 | AG03 | feita |
| T-090 | Folha do homem ferido acima de 8192 px vira quadrado preto no WebGL (J1 do qa-M5): organizar as folhas em várias linhas até 8192 px (tam. P) | M5 | AG08 | feita |
| T-091 | Luta do ferido (qa-M5): fala de fuga e estado "fuga" ao sair (J2), fuga possível e empurrar sem travar a luta (J3), chave "enemy.ferido" (J4) (tam. P) | M5 | AG01 | feita |
| T-092 | Toque: o toque que fecha a fala do ferido conta como ação e a luta abre na rodada 2 (J5 do qa-M5) (tam. P) | M5 | AG01 | feita (conferir no celular) |

## M6 — Primeiras ruas (v0.6.0)
| T-093 | Textos do M6 (decisão 56): ruas, 6–7 casas, igreja-abrigo (fim do Ato I), documentos da evacuação e da água, carro de polícia com a pistola; ajustar roteiro 7.5 (tam. M) | M6 | AG06 | feita |
| T-094 | Arte do bairro por script: casas com fachadas distintas, pátios, cercas, carro de polícia, igreja por fora (tam. G) | M6 | AG08 | feita |
| T-095 | Arte dos interiores das casas (arquitetura distinta por casa) e da igreja (tam. G) | M6 | AG08 | feita |
| T-096 | Mapa das ruas: 5 quadras, pátios, ~10 infectados, carro de polícia, ligação vinda do posto (tam. G) | M6 | AG07 | feita |
| T-097 | Interiores das casas 1–3 (tam. M) | M6 | AG07 | feita |
| T-098 | Interiores das casas 4–7 e da igreja, com fim do Ato I (tam. M) | M6 | AG07 | feita |
| T-099 | Pistola e munição na campanha (achar no carro de polícia) e infectados comuns nos mapas da campanha (tam. M) | M6 | AG01 | feita |
| T-100 | Furtividade na campanha: agachar, ruído e visão dos infectados; fala ao ver o primeiro grupo (tam. M) | M6 | AG01 | feita |
| T-101 | Inventário, baú da igreja e tela de mapa (tam. M) | M6 | AG02 | feita |
| T-102 | GDD do M6 (tam. P) | M6 | AG04 | feita |
| T-104 | Recursos do Ato I (decisão 61): ~36 balas e 3 curativos + 1 kit no total, espalhados nas ruas, casas e igreja (tam. P) | M6 | AG07 | feita |
| T-105 | Salvar à mão (decisão 61): interação `salvar` que grava o save/checkpoint com fala de confirmação; um ponto na igreja (tam. P) | M6 | AG01 | feita |
| T-106 | Botão "REINICIAR SAVE" no menu inicial: confirma e apaga o save da campanha (pedido do dono) (tam. P) | M6 | AG02 | feita |
| T-107 | Correções do qa-M6: fala do 1º grupo antes da emboscada (K1), salvar à mão não sobrescrito pelo autosave (K2), save dentro de casa sem perder itens (K3) (tam. P) | M6 | AG01 | feita |
| T-108 | Correção do qa-M6 (K4): chegada no andar de cima longe do topo da escada nos sobrados (tam. P) | M6 | AG07 | feita |
| T-103 | Validação enxuta do M6 (decisão 54) (tam. P; última) | M6 | AG03 | feita |

## M7 — Polimento (v0.7.0)
| T-109 | Áudio por script: passos, tiros, recarga, golpes, infectados (gemido, alerta, ataque, morte), portas, itens, UI, ambiente (vento, chuva, noite) e trilha simples (tam. G) | M7 | AG08 | feita |
| T-110 | Sistema de áudio: autoload com barramentos (Master, Efeitos, Ambiente, Música), sons ligados aos eventos do jogo, volume salvo (tam. M) | M7 | AG01 | feita |
| T-111 | Menus: título, opções (volume, tamanho do texto, idioma), pausa e créditos (tam. M) | M7 | AG02 | feita |
| T-112 | Tela "FIM DO ATO I" mantendo o save para o Ato II (decisão 62) (tam. P) | M7 | AG02 | feita |
| T-113 | Tradução para inglês de textos e UI (tam. M) | M7 | AG06 | feita |
| T-114 | Celular: desempenho no mapa das ruas, PWA, revisão do toque (tam. M) | M7 | AG07 | feita (conferir no celular) |
| T-115 | Equilíbrio: dano, vida, munição e dificuldade com a simulação (tam. M) | M7 | AG04 | feita |
| T-116 | Animação de agachar (tam. P) | M7 | AG08 | feita |
| T-117 | Limpeza: fala `igreja_ver` e "fôlego" no doc de combate (tam. P) | M7 | AG06 + AG04 | feita |
| T-118 | GDD do M7 (tam. P) | M7 | AG04 | feita |
| T-119 | Validação enxuta do M7 (decisão 54) (tam. P; última) | M7 | AG03 | feita |
| T-120 | Brilho em itens e pontos de interesse (estilo clássico) (tam. P) | M7 | AG01 | feita |
| T-121 | Corrigir L1: música do título cortada ao sair da partida (tam. P) | M7 | AG01 | feita |
| T-122 | Corrigir L2: arrasto sobre infectado abre a luta no toque (tam. P) | M7 | AG07 | feita |

## M8 — Demo do Ato I (v1.0.0)
| T-123 | Créditos com "marcalsantarem" (decisão 67) (tam. P) | M8 | AG02 | feita |
| T-124 | Limpeza técnica: pistola vem da viatura nos dados; aviso de memória vazada nos testes (tam. P) | M8 | AG07 | feita |
| T-125 | Capturas (6 a 8, PT e EN) e GIF curto do jogo (tam. P) | M8 | AG08 | feita |
| T-126 | Trailer em vídeo de 30 a 60 s gravado do jogo, com música e texto (tam. M) | M8 | AG08 | feita |
| T-127 | Textos da página de apresentação em PT e EN (tam. P) | M8 | AG06 | feita |
| T-128 | Página de apresentação antes do jogo (PT/EN, capturas, GIF, trailer, JOGAR) no build do Netlify (tam. M) | M8 | AG07 | feita |
| T-129 | GDD do M8 (tam. P) | M8 | AG04 | feita |
| T-130 | Validação enxuta do M8, com a página e o build de produção (tam. P; última) | M8 | AG03 | feita |

## M9 — Centro (v1.1.0)
| T-131 | Textos do centro: nomes da praça, ruas, 4 a 5 restaurantes/lojas, falas, documentos com pistas do surto antigo e a pista da delegacia, em PT e EN (tam. M) | M9 | AG06 | feita |
| T-132 | Regras da faca de cozinha (dano, rapidez, silêncio) com simulação (tam. P) | M9 | AG04 | feita |
| T-133 | Arte do centro: fachadas, praça, interiores dos restaurantes/lojas e a faca (tam. G) | M9 | AG08 | em andamento |
| T-134 | Mapa do centro (praça, ~15 infectados de dia), ligado às ruas do M6 (tam. G) | M9 | AG07 | em andamento |
| T-135 | Interiores dos 4 a 5 restaurantes/lojas (tam. M) | M9 | AG07 | a fazer |
| T-136 | Abertura do Ato II: manhã na igreja a partir do save do Ato I; CAMPANHA continua (tam. M) | M9 | AG01 | em andamento |
| T-137 | Faca de cozinha no jogo e fim do M9 com a pista da delegacia (tam. M) | M9 | AG01 | a fazer |
| T-138 | GDD do M9 (tam. P) | M9 | AG04 | a fazer |
| T-139 | Validação enxuta do M9 (tam. P; última) | M9 | AG03 | a fazer |

## Fora de marco
| T-037 | Tela deslocada no iPhone com o app instalado (PWA): faixa em cima e botões cortados (tam. P) | Fora de marco | AG07 | feita (confirmar no iPhone) |
| T-031 | Jogo instalável como PWA no celular: tela cheia, paisagem, offline, ícones (pedido do dono) (tam. P) | Fora de marco | AG07 | feita |
| T-018 | Infectado comum: vistas de costas e lado no script Lua (32×48) (tam. P; depois da T-017) | Fora de marco | AG08 | feito |
| T-017 | Protagonista: vistas de costas e lado no script Lua (32×48) (tam. P) | Fora de marco | AG08 | feito |
| T-013 | Prompts de IA das vistas de costas e lado do protagonista e do infectado (tam. P) | Fora de marco | AG08 | feita |
| T-010 | Script Lua do infectado comum para o Aseprite a partir da referência do dono (tam. P; depois da T-009) | Fora de marco | AG08 | feita |
| T-009 | Script Lua do protagonista para o Aseprite a partir da referência do dono (tam. M) | Fora de marco | AG08 | feita |
| T-008 | Amostra de sprites e tiles gerados por script para o dono avaliar o formato (tam. P) | Fora de marco | AG08 | feita |
| T-007 | Adaptar o protótipo HTML/JS do dono ao combate por turnos, só para testar a mecânica; descartável, fora do repositório (tam. M) | Fora de marco | AG01 | feita |
- Perguntas 4 (Sarah com vida zerada) e 5 (como o protagonista aprende) da proposta de combate: decidir antes do Ato II.
