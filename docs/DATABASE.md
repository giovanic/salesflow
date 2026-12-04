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

## Sprint 2 — CRM

Todas com `organization_id NOT NULL` e **FK composta** `(organization_id, x_id)` para cada referência a outra tabela da organização.

| Tabela | Principais colunas | Índices / restrições |
|---|---|---|
| `pipeline_stages` | `name`, `kind` (open/won/lost), `position`, `color` | nome único por organização (sem diferenciar maiúsculas); check de `kind` |
| `tags` · `taggings` | `name`, `color` · `tag_id`, `taggable_type/id` | nome único por organização; tagging único por (tag, registro); cascade ao apagar a tag |
| `companies` | `name`, `legal_name`, `document` (CNPJ, dígitos), `domain` (citext), `website`, `phone`, `segment`, `size`, `city`, `state`, `linkedin_url`, `description`, `source`, `created_by_id` | `document` único por organização quando preenchido; índice em `domain`; trigram (`pg_trgm`) em `name` |
| `contacts` | `name`, `email` (citext), `phone`, `job_title`, `company_id`, `linkedin_url`, `notes`, `legal_basis`, `source`, `created_by_id` | `legal_basis NOT NULL` com check; e-mail único por organização; trigram em `name` |
| `leads` | `contact_id`, `company_id`, `pipeline_stage_id`, `owner_id`, `estimated_value`, `source`, `lost_reason`, `notes`, `stage_changed_at`, `last_activity_at`, `created_by_id` | check "contato **ou** empresa"; check `estimated_value >= 0`; `owner_id` vira nulo se o usuário for apagado |
| `activities` | `kind` (call/email/meeting/note/task), `subject`, `body`, `outcome`, `occurred_at`, `due_at`, `completed_at`, `lead_id`, `contact_id`, `company_id`, `user_id` | check de `kind`; pelo menos um alvo; índice parcial de tarefas abertas; cascade a partir do lead |
| `history_events` | `subject_type/id`, `actor_id`, `action`, `changeset`, `metadata` | `(organization_id, subject_type, subject_id, created_at)`; imutável na aplicação |
| `data_imports` | `kind`, `status`, `filename`, `headers`, `mapping` (jsonb), `options`, contadores, `row_errors` (até 500), `error_message`, `idempotency_key`, `started_at`, `finished_at` | `idempotency_key` único por organização; checks de `kind` e `status`; arquivo no Active Storage |
| `data_exports` | `resource`, `filters`, `status`, `row_count`, `error_message`, `finished_at`, `expires_at`, `user_id` | arquivo no Active Storage, apagado pelo `DataExportPurgeJob` ao expirar |

Também: tabelas do Active Storage (UUID), extensão `pg_trgm` e uma migration de dados que cria as etapas padrão nas organizações existentes e adiciona `crm.configure` às funções de administrador e gestor comercial. As 12 migrations foram verificadas com rollback e nova execução (schema idêntico).

## Próximas sprints

O modelo completo da especificação (CRM, campanhas, comunicação, IA, billing) entra por sprint, sempre com `organization_id NOT NULL`, índices iniciados por `organization_id` e FKs compostas quando uma linha referencia outra da mesma organização.
