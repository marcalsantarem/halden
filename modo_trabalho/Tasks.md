# Marcos e tasks

## Marcos

- O projeto é dividido em **marcos** (M1, M2, M3…). Cada marco é uma entrega jogável/usável e vira **uma versão** (`v0.2.2`) com PR e tag.
- O roteiro fica em `docs/roadmap.md`: marco, versão, nome e objetivo de uma linha.
  ```
  | M4 | v0.2.2 | Núcleos | árvore de talentos |
  ```
- Marcos pequenos e frequentes são melhores que marcos grandes: o dono testa mais cedo e corrige o rumo.

## Rodada de definição (decisão 12)

- Antes de quebrar um marco, o AG00 lê o roadmap, as decisões e a narrativa do assunto e faz ao dono as perguntas sobre os pontos em aberto (até 4 por vez, com opções e uma recomendada).
- As respostas viram **decisões** em `docs/decisoes.md` e só então as tasks são criadas, já com os briefings da primeira onda.
- O AG00 apresenta a lista e pede autorização para disparar ([Delegacao.md](Delegacao.md)).

## Tasks

- Cada marco é quebrado em **tasks** numeradas (`T-203`), registradas em `docs/backlog.md`, numa tabela:
  ```
  | T-205 | Partida aplica os Núcleos comprados (via MatchConfig) (tam. M) | M4 | AG01 | feita |
  ```
  Colunas: id · descrição curta · marco · agente(s) · estado (`a fazer`, `em andamento`, `feita`, com nota curta se houver ressalva).
- **Uma task, um agente dono.** Quando duas áreas são necessárias, a task cita as duas (`AG04 + AG05`), mas cada uma recebe seu próprio briefing com arquivos separados.
- **Tamanho:** P = até 1 sessão de agente, M = 1 a 2, G = 3 ou mais. Task G costuma ser quebrada.
- Os ids nunca são reaproveitados. Task nova no meio do marco pega o próximo id livre (ex.: `T-299` dentro do M4).

## Ordem típica de um marco

1. **Design** (dados, regras, custos): o agente de meta-jogo ou de gameplay. As outras tasks dependem dele.
2. **Arte** pode correr em paralelo ao design: primeiro os prompts, depois os lotes conforme o dono gera as imagens ([Arte_dono.md](Arte_dono.md)). O jogo usa placeholders até a arte chegar.
3. **Lógica** e **efeitos** (pura, testável, sem tela).
4. **Tela / UI** em cima da lógica.
5. **VFX / áudio** em cima da tela.
6. **Balanceamento** (simulação ou bot).
7. **Validação e fechamento** (QA + líder): sempre a última task do marco, que termina na tag ([Validacao.md](Validacao.md), [Deploy.md](Deploy.md)).

## Paralelismo

- O líder dispara em **ondas**: tudo que não depende de outra task e não toca nos mesmos arquivos roda junto.
- Quando duas tasks precisam conversar (ex.: a lógica entrega bônus que a partida usa), o líder define o **contrato** (nomes, formato) nos dois briefings para os agentes trabalharem em paralelo. Quem cria um campo compartilhado vai primeiro, ou o outro confere se ele existe antes de usar.
- Se o dono pedir para disparar uma task que depende de outra ainda não pronta, o líder explica e dispara na ordem certa, avisando.

## Ressalvas e mudanças do dono

- Achados do QA viram tasks no mesmo marco: uma por achado quando os donos são diferentes (ex.: `T-178` GDD do AG06 e `T-179` menu do AG02), ou uma task de ressalvas quando é um agente só. Disparo com autorização, como qualquer task.
- Pendências que o dono adia viram tasks "Para o M14: …" na seção **Fora de marco** do backlog.
- Mudança de ideia do dono no meio do marco vira **decisão** ([Decisoes.md](Decisoes.md)) e uma task nova, antes de fechar o marco.
