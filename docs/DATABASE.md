# Banco de dados

PostgreSQL 16, chaves primárias UUID (`gen_random_uuid()`), `citext` para e-mails. Migrations reversíveis (verificado com rollback completo na Sprint 1).

## Sprint 1

| Tabela | Tenant? | Principais colunas | Índices / restrições |
|---|---|---|---|
| `users` | não | `name`, `email` (citext), `password_digest`, `platform_admin`, `locale`, `last_sign_in_at` | `email` único |
| `organizations` | é o tenant | `name`, `slug`, `status` (active/suspended), `document` (CNPJ, dígitos), `segment`, `company_size`, `timezone` (IANA), `locale`, `settings` (jsonb), `onboarding_completed_at` | `slug` único; check de `status` |
| `sessions` | não | `user_id`, `current_organization_id`, `ip_address`, `user_agent`, `last_active_at`, `expires_at` | cascade ao apagar usuário; nullify ao apagar organização |
| `roles` | sim | `key`, `name`, `description`, `permissions` (text[]), `system` | `(organization_id, key)` único; `(organization_id, id)` único (alvo das FKs compostas) |
| `memberships` | sim | `user_id`, `role_id`, `status`, `invited_by_id` | `(organization_id, user_id)` único; **FK composta** `(organization_id, role_id) → roles` |
| `invitations` | sim | `email`, `role_id`, `token_digest` (SHA-256), `expires_at`, `accepted_at`, `accepted_by_id`, `revoked_at`, `invited_by_id` | `token_digest` único; único parcial `(organization_id, email)` para convites abertos; **FK composta** para `roles` |
| `audit_logs` | sim (nullable) | `actor_id`, `action`, `auditable_type/id`, `changeset`, `metadata`, `ip_address`, `request_id`, `created_at` | `(organization_id, created_at)`, `(auditable_type, auditable_id)`; imutável na aplicação |

`organization_id` nulo em `audit_logs` = evento de conta (cadastro, login, troca de senha), visível só para a plataforma.

## Próximas sprints

O modelo completo da especificação (CRM, campanhas, comunicação, IA, billing) entra por sprint, sempre com `organization_id NOT NULL`, índices iniciados por `organization_id` e FKs compostas quando uma linha referencia outra da mesma organização.
