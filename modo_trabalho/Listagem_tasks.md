# Listagem de tasks

Toda vez que o líder fecha uma etapa, ou o dono pede a lista de tasks, a resposta usa **sempre** este modelo.

## Modelo

**M4 (v0.2.2): Núcleos**
- ✅ T-203 AG04 (Sistemas): design da árvore de Núcleos
- ✅ T-204 AG04 (Sistemas) + AG05 (Backend): lógica dos Núcleos, compra e save
- 🔄 T-207 AG02 (UI): tela de Núcleos
- ⬜ T-210 AG03 (QA): validação e tag v0.2.2

**M5 (v0.2.3): Módulos**
- ⬜ T-211 AG04 (Sistemas): design dos Módulos

## Regras

- **Agrupado por marco.** Título do marco em negrito, com a versão e o nome: `**M4 (v0.2.2): Núcleos**`.
- **Uma linha por task:** ícone, id, agente e descrição curta; dependência entre parênteses quando houver ("depois da T-182").
- **Ícones:**
  - ✅ feita
  - 🔄 em andamento (agente trabalhando agora)
  - ⬜ a fazer
- **Agente sempre com o nome:** `AG04 (Sistemas)`, nunca só `AG04`.
- Mostrar o **marco atual inteiro** (feitas e pendentes) e o **próximo** quando fizer sentido.
- Tasks feitas em bloco podem ser resumidas numa linha (`✅ T-203 a T-209: árvore, lógica, efeitos…`).
- **Sem tabelas.** Simples e visual.
- Os dados vêm de `docs/backlog.md`. A lista e o backlog precisam bater.
- Depois da lista, uma linha **"Próximo passo:"** com o que vem e, se depender do dono, a pergunta de autorização (ex.: "Próximo passo: posso disparar a T-211 e a T-214 juntas?").
