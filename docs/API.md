# API REST — /api/v1

Formato JSON. Sessão por cookie httpOnly `sf_session` (definido no login/cadastro). A organização ativa é a da sessão; parâmetros `organization_id` no corpo são ignorados (exceto ao trocar de organização, quando o vínculo é validado).

## Convenções

**Sucesso**

```json
{ "data": { ... } }
{ "data": [ ... ], "meta": { "pagination": { "page": 1, "per_page": 25, "total": 42, "total_pages": 2 } } }
```

**Erro**

```json
{ "error": { "code": "validation_failed", "message": "Nome é muito curto", "details": { "name": ["é muito curto"] } } }
```

| HTTP | `code` | Quando |
|---|---|---|
| 400 | `bad_request` | Parâmetro obrigatório ausente |
| 401 | `unauthenticated` | Sem sessão / sessão expirada ou revogada / credenciais inválidas |
| 403 | `forbidden` | Sem permissão (inclui `details.missing_permissions` em tentativa de escalada) |
| 403 | `organization_required` | Rota de organização sem organização ativa |
| 404 | `not_found` | Não existe **ou é de outra organização** (não revela a diferença) |
| 409 | `conflict` | Convite duplicado, membro existente, convite já aceito |
| 422 | `validation_failed` · `invalid_token` · `business_rule_violation` | Validação, link inválido/expirado, regra de negócio |
| 429 | `rate_limited` | Excesso de tentativas |
| 500 | `internal_error` | Mensagem inclui o `request_id` para o suporte |

Paginação: `?page=1&per_page=25` (máx. 100).

## Endpoints (Sprint 1)

| Método e caminho | Autenticação | Permissão | Descrição |
|---|---|---|---|
| `POST /auth/sign_up` | — | — | `{name, email, password}` → cria conta e sessão (10/h por IP) |
| `POST /auth/sign_in` | — | — | `{email, password}` → sessão; ativa a 1ª organização (10/3 min por IP) |
| `DELETE /auth/sign_out` | sim | — | Revoga a sessão |
| `POST /auth/passwords` | — | — | `{email}` → sempre 202 (5/15 min) |
| `PUT /auth/passwords/:token` | — | — | `{password}` → troca a senha e encerra todas as sessões |
| `GET /me` | sim | — | Usuário, organizações, organização ativa e permissões |
| `PUT /session` | sim | membro | `{organization_id}` → troca a organização ativa |
| `GET /organizations` | sim | — | Organizações do usuário |
| `POST /organizations` | sim | — | Cria (criador vira proprietário) e ativa |
| `GET /organization` | sim | membro | Organização ativa |
| `PATCH /organization` | sim | `organization.manage` | Dados; `onboarding_completed: true` conclui o onboarding |
| `GET /memberships` | sim | `members.read` | Paginado; `?status=active|suspended` |
| `PATCH /memberships/:id` | sim | `members.manage` | `{role_id?, status?}` |
| `DELETE /memberships/:id` | sim | `members.manage` | Remove o acesso |
| `GET /invitations` | sim | `members.read` | Convites pendentes |
| `POST /invitations` | sim | `members.manage` | `{email, role_id}` |
| `POST /invitations/:id/resend` | sim | `members.manage` | Novo link (invalida o anterior) |
| `DELETE /invitations/:id` | sim | `members.manage` | Revoga |
| `GET /invitation_tokens/:token` | — | — | Dados públicos do convite (30/10 min) |
| `POST /invitation_tokens/:token/accept` | sim (e-mail convidado) | — | Aceita e ativa a organização |
| `GET /roles` | sim | `members.read` | Funções com contagem de membros |
| `POST /roles` · `PATCH /roles/:id` · `DELETE /roles/:id` | sim | `roles.manage` | Funções personalizadas e permissões |
| `GET /permissions` | sim | — | Catálogo agrupado |
| `GET /audit_logs` | sim | `audit_logs.read` | Paginado; `?action_name=` |

Fora do prefixo: `GET /up` e `GET /health/ready`.

## Pendente

- Especificação OpenAPI gerada a partir dos request specs (Sprint 2).
- `Idempotency-Key` em operações de envio e importação (Sprints 2 e 4).
- Rate limit por organização/plano (Sprint 6).
