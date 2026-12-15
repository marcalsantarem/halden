# Material de divulgação (T-125, BRF-120)

Capturas e GIF do jogo de verdade (Godot 4.7, cena `campanha.tscn`), gravados numa cópia do projeto fora do repositório. Sem HUD de depuração. As capturas são o quadro interno de 384×216 ampliado 5× sem filtro (vizinho mais próximo).

## capturas/ (1920×1080, PNG)

| Arquivo | O que mostra |
|---|---|
| `01_lanchonete_noite.png` | Prólogo: estrada e lanchonete à noite, com chuva e a lanterna acesa. |
| `02_floresta.png` | Floresta de dia, com neblina: trilha e a madeireira abandonada. |
| `03_posto.png` | Posto de gasolina na entrada de Ashford (dia, neblina). |
| `04_ruas_vale_norte.png` | Ruas do Bairro Vale Norte: faixa de pedestres e o primeiro grupo de infectados na neblina. |
| `05_casa.png` | Interior de uma casa (casa dos Holm), com a lanterna. |
| `06_igreja.png` | Fachada da igreja, com o portão e o letreiro (em português, decisão 67) e o brilho de item na porta. |
| `07_lanterna_escuro.png` | Corredor do motel à noite: só a lanterna ilumina. |
| `08_luta_pt.png` / `08_luta_en.png` | Luta por turnos na rua: tiro acertado, "Emboscada!" e o grupo avançando (interface em PT e em EN). |

Só a luta tem texto de interface; as demais saem sem HUD (uma versão só).

## gif/

| Arquivo | O que mostra |
|---|---|
| `ashford_lanterna.gif` | 768×432, 3,8 s em loop, 3,7 MB. Jonah sai de trás do carro com a lanterna e um infectado entra no facho, na faixa de pedestres; os outros vêm atrás na neblina. Sem HUD. |

## trailer/ (T-126, BRF-122)

Gravado do jogo rodando (Godot 4.7, modo Movie Maker a 30 qps, numa cópia do projeto fora do repositório), quadro interno 384×216 ampliado 5× sem filtro. Textos na fonte pixel do jogo; som é o próprio jogo (chuva, passos, tiros, infectados) com `musica_menu` e `musica_tensao` por baixo.

| Arquivo | O que é |
|---|---|
| `ashford_trailer.mp4` | Trailer em PT: 1920×1080, H.264 + AAC, 42 s, 16,2 MB. |
| `ashford_trailer_en.mp4` | O mesmo trailer com os textos em EN (e a interface da luta em EN), 42 s, 16,3 MB. |
| `capa.png` | Quadro de capa (1920×1080): Jonah apontando a lanterna para um infectado na faixa, à noite, com "ASHFORD". Sem texto traduzível. |

Sequência: tela preta com chuva → estrada e lanchonete na chuva ("Uma tempestade fecha a estrada às três da manhã.") → floresta na neblina ("Do outro lado da mata, uma cidade vazia espera.") → posto → ruas do Vale Norte com infectados ("E não está vazia.") → lanterna no escuro sobre o grupo ("Você não é herói.") → luta por turnos (emboscada, dois infectados caem) → igreja por fora e por dentro ("A noite está chegando.") → título ASHFORD, frase de efeito e "Demo gratuita do Ato I". Frases tiradas de `textos_pagina.json`.
