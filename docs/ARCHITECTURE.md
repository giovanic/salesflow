# Arquitetura

## Visão geral

```
Navegador ──► SPA React (Vite em dev / nginx em produção)
                 │  /api/* na mesma origem (proxy) — cookie de sessão httpOnly, sem CORS
                 ▼
            Rails 8.1 API (/api/v1) ──► PostgreSQL 16
                 │                     ▲
                 ▼                     │
            Redis 7 ◄──── Sidekiq 8 (filas: critical, communications, webhooks, imports, ai, analytics, default, mailers, low)
                                   │
                                   ├──► SMTP (Mailpit em dev; provedor transacional em produção) — e-mails do sistema
                                   └──► adaptadores de canal (Sprint 4): SMTP/IMAP da caixa do cliente,
                                        WhatsApp Cloud API (Meta), sandbox
Meta ──► POST /webhooks/whatsapp/:token (fora de /api/v1, assinatura HMAC) ──► webhook_events ──► Sidekiq
```

Monólito modular: um deploy, módulos separados por pasta/namespace (ADR-001).

## Backend

Fluxo de uma requisição:

1. `set_request_context` — request_id, IP e user agent em `Current` (vão para a auditoria).
2. `Authentication` — lê o cookie assinado `sf_session`, carrega a linha de `sessions` (revogável). Sem sessão válida → 401.
3. `TenantContext` — a organização ativa vem de `sessions.current_organization_id` (servidor), nunca de parâmetro. A participação (`memberships`) é revalidada a cada requisição; membro removido/suspenso ou organização suspensa perde o acesso na hora. Define `Current.organization` e `ActsAsTenant.current_tenant`.
4. Controller fino: `authorize` (Pundit) → serviço de domínio → serializer.
5. `verify_authorized` (after_action) falha se a ação esquecer de autorizar.

| Pasta | Responsabilidade |
|---|---|
| `app/controllers/api/v1` | HTTP: parâmetros, autorização, resposta |
| `app/services/<módulo>` | Regras de negócio e transações (`Classe.call`) |
| `app/policies` | Pundit. `AuthorizationContext(user, membership)` é o `pundit_user`; padrão é negar |
| `app/serializers` | JSON das respostas (POROs, sem gem) |
| `app/queries` | Consultas complexas (a partir da Sprint 2) |
| `app/jobs` | Assíncrono. `TenantJob` para tudo que toca dados de organização |
| `app/errors` | `ApplicationError` e subclasses com código estável para a API |
| `app/adapters/channels` | Provedores de canal (Sprint 4): `SmtpImap`, `WhatsappCloud`, `Sandbox`, escolhidos pelo `Registry`; erros classificados em temporário, permanente e credencial recusada |
| `app/adapters/llm` | Provedores de IA (Sprint 5): `Anthropic`, `Sandbox`, escolhidos pelo `Llm::Registry` (ADR-026) |

### Comunicações (Sprint 4)

- **Outbox**: `messages` é a fila. A mensagem nasce `queued` na transação de quem a pediu; `DeliverMessageJob` (fila `communications`) a reivindica com `UPDATE` condicional, revalida supressão, consentimento e a inscrição (travada) e chama o adaptador (ADR-022).
- **Jobs periódicos** (sidekiq-cron, `config/schedule.yml`, a cada minuto, fila `low`):
  - `Communications::SweepJob`: reenfileira mensagens vencidas e as presas em `sending`, eventos de webhook pendentes e uma leitura IMAP (`Communications::ImapPollJob`) por caixa `smtp_imap` ativa;
  - `Cadences::TickJob`: pega as inscrições vencidas com `FOR UPDATE SKIP LOCKED` e enfileira um `RunEnrollmentJob` por inscrição (ADR-023).
  Os dois varrem todas as organizações (`ActsAsTenant.without_tenant` só na seleção); cada item roda num `TenantJob` com a organização dele.
- **Webhooks**: o controller valida a assinatura, grava cada evento uma vez (`webhook_events` único por conta e `external_id`) e responde 200; `ProcessWebhookEventJob` (fila `webhooks`) aplica status e mensagens recebidas.
- **Interrupções**: `Cadences::Interrupt` é chamado por quem detecta o fato (mensagem recebida, reunião criada, etapa ganho/perdido, descadastro, bounce), sempre com a inscrição travada.

### AI Copilot (Sprint 5)

- **Pedido**: `Ai::CreateRequest` valida permissão e acesso ao registro, monta o contexto (`Ai::Context::*`) e o prompt (`Ai::Prompt`), reaproveita um resultado igual das últimas 24 h ou reserva o custo (`Ai::Limits`, organização travada) e enfileira `Ai::RunRequestJob` (fila `ai`).
- **Execução**: o job reivindica o pedido, remonta o contexto com o acesso atual, chama o adaptador com o JSON Schema do recurso, valida a saída (`Ai::SchemaValidator` + checagens do recurso) e grava resultado, tokens e custo só no pedido (ADR-027, ADR-028).
- **Recursos**: `app/services/ai/features/*` — um por recurso, com o mesmo contrato (`subject`, `permitted_params`, `authorize!`, `build_context`, `schema`, `instructions`). Parâmetros por recurso (`max_tokens`, `effort`) e preços em `config/ai.yml`.
- **Varredura**: `Ai::SweepJob` (sidekiq-cron, a cada minuto, fila `low`) marca como falha os pedidos presos há mais de 5 minutos e libera a reserva.

### Privacidade, retenção e planos (Sprint 7)

- **Titulares** (`app/services/privacy`): `LocateSubject` acha os contatos pelo endereço, `AccessReport` monta o relatório (job `Privacy::AccessReportJob`, fila `default`) e `AnonymizeSubject` apaga o dado pessoal em todas as tabelas numa transação. Coluna nova com dado pessoal precisa entrar nele: um teste varre o banco e falha se algo sobrar.
- **Retenção** (`app/services/privacy/retention`): cada regra é um escopo; a prévia da tela conta e a execução age sobre o mesmo escopo. `Privacy::RetentionScheduleJob` (cron diário) abre um `RetentionJob` por organização.
- **Planos** (`app/models/plan.rb`, `app/services/plans`): `Plans::Limits` mede o uso e barra o que é novo nos serviços de convite, lead, importação, integração e campanha (ADR-034).
- **Arquivos**: Active Storage em disco no desenvolvimento e em S3 na produção (ADR-037).

### Multi-tenancy em camadas

1. **Sessão no servidor** define a organização ativa; o cliente não escolhe por parâmetro.
2. **acts_as_tenant com `require_tenant`**: modelos de organização são escopados automaticamente, e consultar sem organização definida *gera erro* em vez de devolver tudo. Fluxos que cruzam organizações de propósito (login, seletor de organizações, link público de convite) usam `ActsAsTenant.without_tenant` explicitamente.
3. **Pundit**: `policy_scope` filtra por `organization_id` e policies conferem `same_organization?` (redundante com a camada 2 de propósito).
4. **Banco**: chaves estrangeiras compostas `(organization_id, role_id) → roles(organization_id, id)` impedem que um membro ou convite aponte para a função de outra organização.
5. **Jobs**: `TenantJob` recebe o `organization_id` como 1º argumento, executa com esse tenant e recusa enfileiramento para organização diferente da ativa.
6. **PostgreSQL RLS** (Sprint 7, ADR-035): toda tabela com `organization_id` tem a política `tenant_isolation`. API e Sidekiq rodam com o papel `salesflow_app`, e `lib/row_level_security.rb` põe a organização ativa na sessão do banco antes da consulta. Migrations e seeds rodam como dono. Tabela nova ganha a política ao fim de `db:migrate`.

## Frontend

- `features/<módulo>`: telas, hooks de dados (TanStack Query) e schemas Zod do módulo.
- `components/ui`: biblioteca de componentes (Button, InputField, SelectField, Card, Dialog sobre `<dialog>` nativo, Table, Badge, Alert, EmptyState, Toaster).
- Estado do servidor: TanStack Query. A query `['me']` é a fonte única de sessão, organização e permissões. Trocar de organização ou usuário **descarta todo o cache** (nunca mostra dado de um tenant no contexto de outro).
- Estado de UI: Zustand (toasts, menu mobile).
- Guardas: `RequireAuth`, `RequireGuest` (respeita `?next=` interno), `RequireOrganization`, `RequirePermission`. Esconder telas é só experiência; a autorização é sempre no backend.

## Ambientes

`development`, `test`, `staging` (cópia de produção com `DATABASE_NAME` próprio) e `production`. Configuração só por variáveis de ambiente; ver `backend/.env.example`.

## Observabilidade

- Logs JSON (uma linha por evento, com `request_id`) em staging/produção.
- `/up` (processo vivo) e `/health/ready` (banco + Redis).
- `GET /health/metrics` (token): filas, Sidekiq, atrasos e RLS; 503 quando há alerta. Limites e reações em [OPERATIONS.md](OPERATIONS.md).
- Erros não tratados viram uma linha JSON `"event":"error"`, sem parâmetros (`lib/logging/error_subscriber.rb`). Um serviço externo entra como mais um assinante (ADR-036).
