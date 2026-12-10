# Git

## Branches

Só existem duas branches permanentes:

| Branch | Papel | Quem escreve |
|---|---|---|
| `dev` | Todo o trabalho do dia a dia | Só o líder (AG00) faz commit e push |
| `main` | Versões fechadas | Ninguém escreve direto. Só recebe Pull Request `dev` → `main` |

- A `main` é **protegida** no GitHub: sem push direto.
- **Não se cria outra branch** (nem por feature, nem por versão) sem pedido explícito do dono. Versões fechadas ficam marcadas por **tag** na `main` ([Deploy.md](Deploy.md)), não por branch.
- Os agentes especialistas **nunca** fazem commit, push, branch, `checkout`, `reset` nem `stash`. Eles só editam os arquivos permitidos no briefing.

## Quando fazer commit

- Ao **fechar uma etapa**: uma task (ou um grupo pequeno de tasks entregues juntas) conferida e com a suíte de testes verde.
- **Só caminhos explícitos** no `git add` (nunca `git add .`/`-A`): outros agentes podem estar com arquivos em andamento.
- **Nunca** commitar trabalho de agente pela metade. Se uma task terminou e outra ainda roda, o líder commita só os arquivos da que terminou (e, se elas dividem um arquivo, só o trecho dela com `git add -p`/patch).
- Arquivos que o dono envia (imagens originais) e documentos do próprio líder (briefings, decisões, backlog) podem ir na hora, em commit próprio.
- **Não** fazer commit a cada pequena alteração. Agrupe.
- Briefings podem ir num commit próprio quando são escritos antes de disparar uma onda de agentes (ex.: `BRF-156 e BRF-157 (T-208, T-209)`).
- Antes do commit: confira o `git status` e não inclua arquivos gerados pela engine ou lixo de build (ex.: `*.import` soltos, `build/`).

## Mensagem de commit

- Em pt-BR, no formato `tipo(área): resumo (T-NNN)`:
  `feat(arte): elementos de arena com a arte do dono (T-164, lote 4)`, `chore: versão 0.13.0 (T-169)`, `docs: rodada do M13 (decisões 143–146, tasks T-180–T-189, BRF-169–172)`.
- Tipos: `feat`, `fix`, `chore`, `docs`, `test`.
- Termina com as linhas de coautoria e de sessão do Claude. Sem identificador de modelo no texto.

## Quando fazer push

- Logo depois de cada commit na `dev`. O líder faz isso **por conta própria**, sem pedir permissão, e avisa o dono no relatório.
- Push na `main`: nunca. Tag: só depois do merge do PR ([Deploy.md](Deploy.md)).
- Push recusado porque a `dev` remota tem commits a mais: `git fetch` + merge, nunca force-push.

## Pull Request

- Sempre `dev` → `main`, **só no fim de um marco** e **só quando o dono pedir** (decisão 76).
- O **líder abre** o PR (via `gh api`); o **merge é sempre do dono** ([Deploy.md](Deploy.md)).
