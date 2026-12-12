# Operação

Como implantar, atualizar, monitorar e recuperar o SalesFlow. Para quem administra o ambiente. A subida descrita aqui foi
conferida com as imagens de produção e um banco vazio (2026-12-12); o provedor de hospedagem ainda não foi escolhido.

## O que roda

| Peça | Imagem | Comando | Observação |
|---|---|---|---|
| Web | `frontend/Dockerfile` (`production`) | nginx, porta 8080 | Entrega a SPA e encaminha `/api` e `/webhooks` ao backend (`API_UPSTREAM`, `NGINX_RESOLVER`) |
| API | `backend/Dockerfile` (`production`) | `bin/rails server -b 0.0.0.0 -p 3000` (padrão) | Aplica as migrations ao subir |
| Sidekiq | a mesma da API | `bundle exec sidekiq -C config/sidekiq.yml` | **Obrigatório**: envios, cadências, importações, IA e retenção são jobs. As tarefas periódicas estão em `config/schedule.yml` |
| PostgreSQL 16 | — | — | Extensões `citext`, `pgcrypto` e `pg_trgm`, criadas pelas migrations |
| Redis 7 | — | — | Filas e limites de requisição. Use persistência (AOF) e `maxmemory-policy noeviction` |

O HTTPS termina antes do nginx (balanceador ou CDN). A aplicação já assume HTTPS: cookies `Secure` e HSTS.

## Variáveis de ambiente

Obrigatórias em staging e produção:

| Variável | Para quê |
|---|---|
| `DATABASE_URL` | Host, usuário e senha, **sem** o nome do banco: `postgres://usuario:senha@host:5432` |
| `REDIS_URL` | Filas e cache |
| `SECRET_KEY_BASE` | `bin/rails secret`. Trocar encerra todas as sessões e invalida os links de descadastro já enviados |
| `AR_ENCRYPTION_PRIMARY_KEY`, `AR_ENCRYPTION_DETERMINISTIC_KEY`, `AR_ENCRYPTION_KEY_DERIVATION_SALT` | `bin/rails db:encryption:init`. Perder essas chaves torna ilegíveis as credenciais das integrações |
| `APP_URL` | Endereço público da SPA (links dos e-mails) |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD`, `MAIL_FROM` | E-mails do sistema: convites e redefinição de senha |
| `ACTIVE_STORAGE_SERVICE=s3` | API e Sidekiq precisam ver os mesmos arquivos. Com o disco local, só funciona se os dois dividirem o volume `/app/storage` |
| `S3_BUCKET`, `S3_ACCESS_KEY_ID`, `S3_SECRET_ACCESS_KEY`, `S3_REGION` | Bucket **privado** (padrão da região: `sa-east-1`) |
| `METRICS_TOKEN` | Libera `GET /health/metrics`. Sem ela, a rota responde 404 |

Opcionais: `S3_ENDPOINT` (S3 compatível: Cloudflare R2, SeaweedFS, MinIO), `API_URL` (webhooks noutro endereço), `DATABASE_NAME`,
`ANTHROPIC_API_KEY`, `AI_MODEL`, `AI_MONTHLY_CREDITS`, `AI_MONTHLY_CREDITS_MAX`, `CORS_ORIGINS` (só se a SPA ficar noutra origem),
`RAILS_LOG_LEVEL`, `RAILS_MAX_THREADS`, `SIDEKIQ_CONCURRENCY`.

`DATABASE_ROLE=salesflow_app` já vem na imagem. Não apague nem mude: é o que liga o isolamento no banco.

As chaves ficam num cofre de segredos, nunca no repositório. Guarde uma cópia das três `AR_ENCRYPTION_*` e da `SECRET_KEY_BASE`
separada das cópias do banco: uma cópia sem as chaves não devolve as credenciais, e juntas elas anulam a criptografia.

## Banco: dono e papel restrito

- O usuário do `DATABASE_URL` é o **dono** das tabelas. Ele roda as migrations e precisa poder criar papéis (`CREATEROLE`), porque a
  primeira migration cria `salesflow_app`. Se o provedor não deixa, crie antes: `CREATE ROLE salesflow_app NOLOGIN;` e
  `GRANT salesflow_app TO <usuário>;`.
- Em execução, API e Sidekiq trocam para `salesflow_app`, sujeito às políticas de RLS: cada consulta só vê a organização ativa.
- Tabela nova com `organization_id` ganha a política sozinha, ao fim de `db:migrate`.
- Comandos de manutenção que precisam do dono: `DATABASE_ROLE= bin/rails ...`.
- **Não use pgbouncer em modo transação**: o papel e a organização ativa ficam na sessão da conexão. Modo sessão funciona.

## Implantar

1. Rode a suíte (o CI já faz) e gere as duas imagens.
2. Faça uma cópia do banco.
3. Suba a API: ela aplica as migrations e só então atende. Com mais de uma réplica, suba uma primeiro.
4. Espere `GET /health/ready` responder 200 e suba o Sidekiq e o web.
5. Confira `GET /health/metrics`: `alerts` precisa estar vazio em até 2 minutos.

**Voltar atrás:** suba a imagem anterior. Se a migration precisar sair também, rode antes, com a imagem nova,
`DATABASE_ROLE= bin/rails db:rollback STEP=n`. Migrations que apagam dados não voltam: use a cópia.

Aumente o tempo de encerramento do Sidekiq para 30 s ou mais: ele devolve à fila o que não terminou.

## Monitorar

O nginx **não** expõe `/up` nem `/health/*`: o monitor acessa a API pela rede interna, ou você publica só essas rotas no balanceador.

| Rota | Uso |
|---|---|
| `GET /up` | O processo está vivo |
| `GET /health/ready` | Banco e Redis respondem; 503 quando um deles cai |
| `GET /health/metrics` (`Authorization: Bearer $METRICS_TOKEN`) | Filas, Sidekiq e atrasos. 503 quando há alerta |

| Alerta | Quando | O que fazer |
|---|---|---|
| `sidekiq_down` | Nenhum processo do Sidekiq | Suba o Sidekiq. Nada se perde: a fila espera no Redis e no banco |
| `cron_stopped` | A varredura de um minuto não roda há 5 minutos | Veja o log do Sidekiq na subida; confira `config/schedule.yml` |
| `queue_slow:<fila>` | Primeiro item da fila espera há mais de 5 minutos | Aumente processos ou `SIDEKIQ_CONCURRENCY`; veja qual job se repete no log |
| `messages_late` | Mensagem de conta ativa atrasada há mais de 10 minutos | Veja `error_code` das mensagens e a situação da conta em Integrações |
| `webhooks_late` | Evento do WhatsApp sem processar há mais de 10 minutos | Fila `webhooks` parada ou erro repetido no job |
| `rls_off` | A conexão não está sujeita ao RLS | `DATABASE_ROLE` sumiu. Corrija **antes** de atender clientes |

Configure o monitor para checar `/health/metrics` a cada minuto e avisar depois de duas falhas seguidas.

**Erros.** Todo erro não tratado vira uma linha JSON `"event":"error"` no log, com classe, origem e `request_id`, sem parâmetros. O
usuário vê o mesmo `request_id` na mensagem. Para mandar a um serviço como o Sentry, acrescente um assinante em
`config/initializers/error_reporting.rb`.

## Cópias de segurança

Precisam ser configuradas na infraestrutura; a aplicação não faz cópias.

- Banco: cópia contínua (PITR) ou diária, guardada por **30 dias**. É também o prazo em que um dado anonimizado ainda existe nas cópias.
- Arquivos: o bucket guarda só importações, exportações e relatórios temporários. Não precisa de cópia.
- Redis: perder o Redis perde os jobs em espera. Mensagens, cadências e webhooks voltam pela varredura, porque o estado fica no banco;
  importações, exportações e convites em andamento precisam ser refeitos.

**Testar a restauração** antes do primeiro cliente e a cada três meses: restaure num banco separado, suba a API apontando para ele e
entre com uma conta. Depois de restaurar em produção, refaça as anonimizações posteriores à cópia ([RETENTION.md](RETENTION.md)).

## Tarefas do dia a dia

| Tarefa | Como |
|---|---|
| Trocar o plano de uma organização | `bin/rails 'plans:set[slug-da-organizacao,growth]'` (fica na auditoria) |
| Ver o plano e o uso | Configurações → Plano e uso, com a função de proprietário |
| Suspender uma organização | `Organization.find_by!(slug: "...").update!(status: "suspended")` no console: todos perdem o acesso na hora |
| Reprocessar falhas | Sidekiq guarda as que esgotaram as tentativas (`Sidekiq::DeadSet`, no console) |
| Incidente de segurança | [INCIDENT_RESPONSE.md](INCIDENT_RESPONSE.md) |

## Capacidade medida

Em desenvolvimento, com RLS ligado e uma organização com 50 mil contatos, 50 mil leads, 200 mil atividades e 100 mil mensagens, a
rota mais lenta respondeu em 0,36 s (busca de leads) e o resumo dos relatórios em 0,34 s. Não houve teste de carga com muitas
pessoas ao mesmo tempo.
