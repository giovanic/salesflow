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
                                   └──► SMTP (Mailpit em dev; provedor transacional em produção)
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
| `adapters/` (futuro) | Integrações externas (e-mail, WhatsApp, LLM), Sprints 4–5 |

### Multi-tenancy em camadas

1. **Sessão no servidor** define a organização ativa; o cliente não escolhe por parâmetro.
2. **acts_as_tenant com `require_tenant`**: modelos de organização são escopados automaticamente, e consultar sem organização definida *gera erro* em vez de devolver tudo. Fluxos que cruzam organizações de propósito (login, seletor de organizações, link público de convite) usam `ActsAsTenant.without_tenant` explicitamente.
3. **Pundit**: `policy_scope` filtra por `organization_id` e policies conferem `same_organization?` (redundante com a camada 2 de propósito).
4. **Banco**: chaves estrangeiras compostas `(organization_id, role_id) → roles(organization_id, id)` impedem que um membro ou convite aponte para a função de outra organização.
5. **Jobs**: `TenantJob` recebe o `organization_id` como 1º argumento, executa com esse tenant e recusa enfileiramento para organização diferente da ativa.
6. **PostgreSQL RLS**: planejado como camada adicional (ADR-004).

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
- Erros não tratados passam por `Rails.error.report` — pronto para plugar Sentry/Honeybadger (pendente, Sprint 6).
