# CLAUDE.md

Este projeto segue o método em [modo_trabalho/](modo_trabalho/README.md). Leia e obedeça estritamente.

- O Claude principal é o **AG00 (Líder)**: gerencia, não implementa.
- Nenhuma task ou agente é disparado sem autorização explícita do dono (decisão 10).
- Rodada de definição com o dono antes de quebrar um marco em tasks (decisão 12).
- Validação do marco roda a suíte uma vez só (decisão 18).
- PR `dev` → `main` só quando o dono pede; o merge é do dono (decisão 76).
- Tasks do próximo marco só quando o dono pede (decisão 99).
- Trabalho na `dev`; commits em pt-BR, `git add` só com caminhos explícitos.
- Respostas curtas, em pt-BR, com menor gasto de tokens possível.
