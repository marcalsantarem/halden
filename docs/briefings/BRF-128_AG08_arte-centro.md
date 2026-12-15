# BRF-128 — T-133 (AG08): arte do centro (M9)

Base: decisões 72 e 73; nomes e descrições em `docs/narrativa.md` (seção "Centro (T-131)") e `data/i18n/centro_pt_BR.json`; kit em `scripts/art/iso/gerar_cenario_iso.py` / `kit_iso.json`, `docs/arte-kit-iso.md`, paleta da decisão 38.

Fazer (por script, determinístico):
- Exterior: Praça do Relógio (relógio parado às 4h10, ponto de ônibus, bancos, chafariz ou canteiros), fachadas comerciais distintas para Restaurante Lareira, Lanchonete do Relógio, Padaria Aurora, Mercearia da Praça e Ferragens Kell (letreiros sem texto legível ou em PT, decisão 67), calçadas largas, faixas, semáforo apagado, bancas, ônibus abandonado, sacos de lixo, vitrines quebradas.
- Interiores: salão e cozinha de restaurante (faca na parede), balcão de lanchonete, padaria (fornos, prateleiras), mercearia (gôndolas), loja de ferragens (prateleiras, escritório com rádio).
- Item: faca de cozinha (ícone de inventário e sprite no chão/parede).
- Atualizar `docs/arte-kit-iso.md` com as peças novas (ids) e prévias em `docs/arte/m9/`.

Em paralelo: AG07 faz o mapa do centro (usa os ids que você documentar; avise no relatório), AG01 a abertura do Ato II. Não mexer em código de jogo, mapas ou textos. Pronto: kit regenerado, `--import` ok, `./scripts/test.sh` verde. Sem git.
