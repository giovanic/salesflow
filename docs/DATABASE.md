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

## Sprint 3 — Operação SDR

Mesmas regras: `organization_id NOT NULL`, FK composta e índices iniciados por `organization_id`.

| Tabela | Principais colunas | Índices / restrições |
|---|---|---|
| `teams` | `name`, `description`, `manager_id`, `auto_assign`, `last_assigned_user_id` (ponteiro do rodízio) | nome único por organização (sem diferenciar maiúsculas) |
| `team_memberships` | `team_id`, `user_id`, `receives_leads` | único `(organization_id, user_id)`: uma equipe por pessoa; cascade a partir da equipe |
| `organizations.default_team_id` | equipe padrão da distribuição automática | FK com `ON DELETE SET NULL` |
| `meetings` | `lead_id`, `booked_by_id`, `assigned_to_id`, `scheduled_at`, `duration_minutes` (5–480), `location`, `notes`, `status` (scheduled/held/no_show/canceled), `outcome`, `canceled_reason`, `status_changed_at`, `created_by_id` | único parcial: uma reunião `scheduled` por lead; checks de situação e duração; índices por `scheduled_at`, `assigned_to_id`, `booked_by_id` e `lead_id` |
| `goals` | `metric`, `period` (week/month), `starts_on`, `target`, `user_id` **ou** `team_id`, `created_by_id` | check de exatamente um alvo e `target > 0`; único por (organização, alvo, indicador, período, início) |

Histórico: `history_events.metadata` passa a guardar `owner_id` e `via` (`auto_assign`/`bulk_assign`) em `created` e `owner_changed`, e `to_kind` e `owner_id` em `stage_changed`. Uma migration de dados preenche `to_kind` dos eventos antigos quando o nome da etapa é único. Índices para os relatórios (atividades por autor e data, eventos de histórico por ação e data) foram escolhidos olhando o `EXPLAIN` com milhares de linhas. As 5 migrations foram verificadas com rollback e nova execução.

## Sprint 4 — Comunicações

Mesmas regras: `organization_id NOT NULL`, FK composta e índices iniciados por `organization_id`.

| Tabela | Principais colunas | Índices / restrições |
|---|---|---|
| `channel_accounts` | `channel` (email/whatsapp), `provider` (smtp_imap/whatsapp_cloud/sandbox), `name`, `user_id`, `default`, `status` (active/error/disabled), `status_message`, `daily_limit`, `settings` (jsonb, não sensível; `templates` do WhatsApp), `credentials` (**criptografado**), `webhook_token`, `verify_token`, `imap_last_uid`, `imap_polled_at`, `last_checked_at` | `webhook_token` único; uma caixa por pessoa e canal; checks de canal, provedor, situação e limite diário |
| `contact_consents` | `contact_id`, `channel` (email/whatsapp/phone), `status` (opted_in/opted_out), `source`, `recorded_at`, `recorded_by_id` | único `(contact_id, channel)`; cascade a partir do contato |
| `suppressions` | `channel`, `address` (e-mail minúsculo ou telefone E.164), `reason`, `source_message_id`, `created_by_id`, `notes` | único `(organization_id, channel, address)` |
| `contacts.phone_e164` | telefone normalizado (55 como país padrão) | índice para casar o WhatsApp recebido |
| `conversations` | `contact_id`, `lead_id`, `channel`, `channel_account_id`, `status` (open/closed), `subject`, `unread_count`, `last_message_at`, `last_inbound_at` | única por (contato, canal, conta); índice por `last_message_at` |
| `messages` | `conversation_id`, `direction`, `channel`, `status` (queued…received), `idempotency_key`, `provider_message_id`, `email_message_id`, `in_reply_to`, `subject`, `body`, `template_*`, `to_address`, `from_address`, `attempts`, `next_attempt_at`, `error_code`, `error_message`, `step_run_id`, `sent_by_id`, `compliance_notice`, datas de envio, entrega, leitura e recebimento | `idempotency_key` único por organização; `provider_message_id` único por conta; `email_message_id` indexado (casar respostas); índice parcial das `queued`/`sending` por `next_attempt_at` (varredura) |
| `webhook_events` | `channel_account_id`, `provider`, `external_id`, `event_type`, `payload`, `status` (pending/processing/processed/failed/ignored), `attempts`, `error_message`, `received_at`, `processed_at` | **único `(channel_account_id, external_id)`** (webhook repetido não duplica) |
| `cadences` · `cadence_steps` | `name`, `status` (draft/active/archived), `send_days`, `send_start_minute`, `send_end_minute`, `stop_on_meeting` · `position`, `kind`, `wait_minutes`, `subject`, `body`, `template_*`, `reply_in_thread` | passo único `(cadence_id, position)` (adiável, para reordenar); checks de janela e de tipo |
| `campaigns` | `name`, `description`, `cadence_id`, `status` (draft/running/paused/finished), `owner_id`, `started_at`, `finished_at` | cadência com campanha não é excluída |
| `cadence_enrollments` | `campaign_id`, `cadence_id`, `lead_id`, `contact_id`, `status`, `stop_reason`, `current_position`, `next_run_at`, `enrolled_by_id`, `stopped_by_id`, `stopped_at`, `completed_at` | **único parcial `(organization_id, lead_id)` para active/paused**; único `(campaign_id, lead_id)`; índice da varredura por `next_run_at`; cascade a partir do lead |
| `cadence_step_runs` | `enrollment_id`, `step_id`, `status` (done/skipped/failed/waiting), `skip_reason`, `message_id`, `activity_id`, `ran_at` | **único `(enrollment_id, step_id)`**: o passo nunca executa duas vezes |
| `activities.cadence_step_run_id` | tarefa criada por passo de ligação ou tarefa | sem FK (a tarefa sobrevive à exclusão da inscrição) |

`messages.step_run_id` e `activities.cadence_step_run_id` são referências soltas de propósito: excluir o lead apaga inscrições e passos em cascata, mas o que foi enviado ao contato continua registrado. As migrations foram verificadas com rollback e nova execução.

## Sprint 5 — AI Copilot

| Tabela | Principais colunas | Índices / restrições |
|---|---|---|
| `ai_requests` | `user_id`, `feature` (8 recursos), registro de origem (`lead_id`, `conversation_id`, `meeting_id` ou `cadence_id`), `params` (jsonb: tom, instrução, período; nos insights, o mapa `pessoas` P→id), `status` (pending/running/succeeded/failed/refused), `input_digest` (SHA-256 de modelo + prompt), `result` (jsonb validado pelo esquema do recurso), `error_code`, `provider`, `model`, `input_tokens`, `output_tokens`, `cache_read_tokens`, `cost_micros`, `reserved_micros`, `latency_ms`, `reused_from_id`, `feedback` (useful/not_useful), `feedback_comment`, `feedback_at`, `applied_at`, `applied_action`, `started_at`, `finished_at` | índices por organização e data, por pessoa e data (limite diário), por registro de origem (parciais), **parcial dos abertos** (reservas e varredura) e de reaproveitamento `(organization_id, user_id, feature, input_digest, created_at)`; checks de recurso, situação, feedback e custos ≥ 0 |
| `organizations.settings["ai"]` | `enabled`, `enabled_at`, `enabled_by_id`, `monthly_credit_limit`, `user_daily_limit` | sem coluna nova; limites validados no serviço (teto `AI_MONTHLY_CREDITS_MAX`) |

Custos em micro-dólares (US$ × 10⁶); 1 crédito = US$ 0,01 (`AiRequest::MICROS_PER_CREDIT`). O pedido não guarda o prompt nem o contexto enviado, só o resumo (`input_digest`) e o resultado.

## Sprint 7 — Privacidade, planos e RLS

| Tabela | Principais colunas | Índices / restrições |
|---|---|---|
| `privacy_requests` | `kind` (access/information/correction/deletion/opposition), `status` (open/in_progress/completed/rejected), `subject_name`, `subject_email`, `subject_phone`, `received_at`, `received_via`, `due_on`, `identity_verified_at`, `identity_verified_by_id`, `contact_ids` (uuid[]), `notes`, `response`, `rejection_reason`, `completed_at`, `completed_by_id`, `created_by_id`, `report_expires_at` | por situação e prazo, por tipo, por conclusão (retenção); checks de tipo e situação; arquivos do relatório no Active Storage |
| `privacy_incidents` | `title`, `description`, `detected_at`, `occurred_at`, `data_categories` (text[]), `affected_subjects`, `risk_level` (low/relevant), `containment`, `status` (open/contained/closed), `notification_due_on`, `anpd_notified_at`, `subjects_notified_at`, `closed_at`, `created_by_id` | por situação e detecção; checks de risco e situação |
| `contacts.anonymized_at` | quando o contato foi anonimizado | contato anonimizado não edita, não exporta e não entra em campanha |
| `suppressions.address_digest` | HMAC-SHA256 do endereço, com chave por organização | único `(organization_id, channel, address_digest)`; `address` passa a poder ser nulo (um dos dois é obrigatório); motivo novo `erasure` |
| `organizations.plan` | pilot/starter/growth/business/enterprise | padrão `pilot`; check com os mesmos valores de `app/models/plan.rb` |
| `organizations.settings["retention"]` | `ai_results_days`, `message_bodies_months`, `inactive_contacts_months` | sem coluna nova; faixas validadas no serviço |
| `messages` (índice `index_messages_outbound_by_month`) | — | conta as mensagens enviadas no mês (limite do plano) |

**Row Level Security** (ADR-035): toda tabela com `organization_id` tem a política `tenant_isolation`, que compara com a sessão do banco (`app.organization_id`) ou libera com `app.all_organizations = 'on'` (`ActsAsTenant.without_tenant`). As políticas **não** aparecem no `schema.rb`: são instaladas ao fim de `db:migrate` e `db:schema:load`. Dono das tabelas e superusuário não estão sujeitos a elas; a aplicação usa o papel `salesflow_app`. Para consultar à mão como a aplicação:

```sql
SET ROLE salesflow_app;
SELECT set_config('app.organization_id', '<uuid da organização>', false);
```

## Próximas tabelas

Toda tabela nova de organização nasce com `organization_id NOT NULL`, índices iniciados por `organization_id` e FKs compostas quando uma linha referencia outra da mesma organização. Se tiver dado pessoal, entra em `Privacy::AnonymizeSubject`.
