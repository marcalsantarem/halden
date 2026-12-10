# BRF-038 — AG04 (com textos de UI) — T-043 Revólver vira pistola; armas do Ato I
**Leia:** `docs/agentes/AG04_sistemas.md`; decisões 27, 28 e 29 em `docs/decisoes.md`; `docs/design/combate-turnos.md` seção 14; `data/combate_ato1.json` (`weapons`, `resources`, `start_act1`, `supply_act1`). **Regra:** respostas curtas; sem commit/push/branches.
**Fazer:**
(1) Renomear a arma `revolver` → `pistol` em todo o projeto: dados, `src/` (systems, sim, match, ui), testes e textos em `data/i18n/` ("PISTOLA"). Rename mecânico: neste caso você pode tocar `src/ui/` e `tests/ui/` **só** para o nome/id/texto da arma. Mantenha os números atuais da pistola por enquanto (a T-042 revê).
(2) Ato I (decisão 28): `start_act1` começa **sem arma**; pé de cabra e pistola são achados no Ato I (pé de cabra na Floresta, pistola no Posto — só registre em `supply_act1`/comentário). Faca não está no Ato I (entra no Ato II); a sala de teste (`resources`) continua com faca, pé de cabra e pistola para testar.
(3) Sem arma em mãos: Atacar indisponível (motivo `no_weapon`) e só Empurrar/Item/Fugir; o jogador pode ficar sem arma equipada.
(4) Atualizar a seção 14 de `docs/design/combate-turnos.md` (nomes; números de faca/pé de cabra ficam para a T-042).
**Permitido:** `data/`, `src/`, `tests/`, `scripts/simular.sh`, `docs/design/combate-turnos.md`. **Proibido:** o resto.
**Pronto quando:** `./scripts/test.sh` passa; `grep -ri revolver src tests data` só acha o que tiver motivo (diga qual).
**Entrega:** até 5 linhas.
