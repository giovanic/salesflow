# Sprint 7.2 a 7.4 — Endurecimento, planos e pilotos (design)

Data: 2026-12-12 · Situação: decisões do Claude (o usuário pediu para terminar a sprint sem perguntas)

A 7.1 (LGPD) tem documento próprio: [2026-12-10-sprint-7-lgpd-design.md](2026-12-10-sprint-7-lgpd-design.md).

## 7.2 Endurecimento

| Decisão | Por quê | Custo se estiver errada |
|---|---|---|
| RLS em toda tabela com `organization_id`, instalado por código depois de migrar | O `schema.rb` não guarda políticas; tabela nova não pode nascer sem | Trocar por `structure.sql` |
| Papel `salesflow_app` por `SET ROLE`, com o mesmo login do dono | Uma credencial só, sem mudança na hospedagem | Injeção de SQL poderia voltar ao dono com `RESET ROLE`; login separado resolve |
| Organização ativa na sessão do banco, enviada só quando muda | Custo perto de zero por consulta | Incompatível com pgbouncer em modo transação |
| Erros em log estruturado e `/health/metrics`, sem Sentry | Nenhum fornecedor foi escolhido e contratar é decisão de negócio | Acrescentar um assinante |
| S3 por variável de ambiente; disco local continua o padrão | API e Sidekiq ficam em máquinas diferentes em produção | — |
| Limites por IP maiores no cadastro (60/h) e no convite (300 em 10 min) | Um time inteiro atrás do mesmo IP era barrado | Baixar os números |

Desempenho: medido com 50 mil leads antes de mexer. A rota mais lenta ficou em 0,36 s, então nada foi otimizado.

## 7.3 Planos e limites

- Nomes, preços e os seis limites vêm do PRD. Os **números** dos limites são proposta minha e precisam de revisão de negócio.
- Organizações existentes e novas ficam no plano **Piloto**, sem custo e folgado. Ele não aparece para quem está em outro plano.
- O limite só barra o que é novo. Nada some nem trava ao mudar para um plano menor.
- Mensagens esgotadas: a cadência espera um dia e tenta de novo, em vez de pular o passo. Responder uma conversa nunca é barrado.
- A troca de plano é feita por nós (`plans:set`). **Fora do escopo:** cobrança, cartão, nota fiscal e troca pela tela, que dependem de
  escolher um meio de pagamento.

## 7.4 Documentação e pilotos

`OPERATIONS.md` (implantar, monitorar, recuperar) e `PILOT_GUIDE.md` (o que falta antes do primeiro cliente e como conduzir). A subida
com as imagens de produção foi feita de verdade e achou três defeitos, corrigidos: o primeiro deploy abortava no seed, o nginx
recusava planilhas acima de 1 MB e o contêiner do Sidekiq ficava "unhealthy".
