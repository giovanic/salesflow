# Sprint 7.1 — LGPD: plano de implementação

> **Para agentes:** SUB-SKILL OBRIGATÓRIA: use superpowers:subagent-driven-development (recomendado) ou superpowers:executing-plans para executar este plano tarefa a tarefa. Os passos usam caixas (`- [ ]`) para acompanhamento.

**Objetivo:** solicitações de titulares (acesso, informação, correção, exclusão por anonimização, oposição), retenção automática e registro de incidentes, em `/configuracoes/privacidade`.

**Arquitetura:** monólito Rails (ADR-001). Tabelas novas `privacy_requests` e `privacy_incidents`; serviços em `app/services/privacy/*` (`AddressDigest`, `LocateSubject`, `AnonymizeSubject`, `AccessReport`, `Retention::*`); jobs `Privacy::AccessReportJob` e `Privacy::RetentionJob` (`TenantJob`), agendados por `Privacy::RetentionScheduleJob` (cron). SPA React em `src/features/privacy`.

**Stack:** Rails 8.1, PostgreSQL 16, Sidekiq 8 + sidekiq-cron, Active Storage; React 19, TanStack Query, Vitest, Playwright.

**Spec:** [docs/superpowers/specs/2026-12-10-sprint-7-lgpd-design.md](../specs/2026-12-10-sprint-7-lgpd-design.md). Leia o spec antes de cada tarefa; este plano não repete as regras de lá.

## Restrições globais

- Toda tabela nova: `id: :uuid`, `organization_id NOT NULL` (FK `on_delete: :cascade`), índice único `(organization_id, id)`, índices começando por `organization_id`, FKs compostas `(organization_id, x_id)` (modelo: `db/migrate/*_create_meetings.rb`), check constraints para enums, migrations reversíveis.
- Modelos com `acts_as_tenant :organization`; serviços `ApplicationService`; erros `ApplicationError::{Forbidden,Conflict,BusinessRule}`; JSON por `render_data`/`paginate` (`docs/API.md`); registro de outra organização → 404.
- **Nenhuma permissão nova.** Tudo exige `privacy.manage`.
- Jobs de organização herdam `TenantJob` (1º argumento `organization_id`); tarefas periódicas em `config/schedule.yml`, fila `low`.
- Marcador único de texto removido: `Privacy::REMOVED = "[removido]"` (em `app/services/privacy.rb`).
- Prazos: solicitação `due_on = received_at (fuso da organização) + 15 dias`; incidente `notification_due_on = detected_at + 3 dias úteis` (seg–sex, sem feriados); relatório por 7 dias.
- Retenção fixa: payload de webhook 30 dias; arquivo e `row_errors` de importação 30 dias após `finished_at`; sessões 30 dias após `expires_at`; `email` de convites aceitos/revogados/vencidos após 90 dias; auditoria 5 anos; solicitações e incidentes concluídos 5 anos após `completed_at`/`closed_at`.
- Retenção configurável (`organizations.settings["retention"]`): `ai_results_days` padrão 90 (30–365); `message_bodies_months` padrão `nil` (6–60); `inactive_contacts_months` padrão `nil` (12–60).
- Request specs geram a OpenAPI; negativos e isolamento com `openapi: false`. Ao fim de cada tarefa de backend que mude a API: `OPENAPI=1 bundle exec rspec spec/requests` e commitar `backend/doc/openapi.yaml`.
- Testes no worktree com banco próprio: `export TEST_ENV_NUMBER=_s7 DATABASE_URL=postgres://salesflow:salesflow@localhost:5436` (o banco `salesflow_test_s7` já existe; depois de migration nova, `RAILS_ENV=test bin/rails db:migrate`).
- Frontend: só `src/components/ui` + Tailwind (ADR-009), markup copiado da tela vizinha indicada; textos pt-BR; toda tela nova com tutorial em `features/tutorials/content.ts`. Antes do commit: `npm run lint && npm run typecheck && npx vitest run`.
- Backend antes do commit: `bundle exec rubocop` e os specs da tarefa. Commits em português, `Sprint 7: …`, terminando com `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Foco da revisão

1. **Endereço com maiúsculas, espaços ou telefone em outro formato** (`" Ana@X.com "`, `(11) 98888-7777`) → o resumo HMAC é calculado depois da normalização e bloqueia o mesmo endereço digitado de outro jeito. Teste na Tarefa 1.
2. **Anonimização executada duas vezes** (clique duplo ou nova tentativa) → a segunda não quebra, não muda nada e devolve contagens zeradas. Teste na Tarefa 4.
3. **Titular com dois contatos** (um pelo e-mail, outro pelo telefone) → o localizador mostra os dois e a anonimização cobre os dois. Teste nas Tarefas 3 e 4.
4. **Titular reimportado com o mesmo e-mail depois da exclusão** → o contato novo é criado, mas nenhum canal envia. Teste na Tarefa 8 (teste crítico 9).
5. **Incidente detectado numa sexta às 23h no fuso da organização** → prazo na quarta seguinte, não na terça. Teste na Tarefa 6.

---

### Task 1: Supressão por resumo do endereço

**Arquivos:**
- Criar: migration `add_address_digest_to_suppressions` (coluna `address_digest` string, `address` passa a aceitar nulo, índice único `(organization_id, channel, address_digest)`, check `address IS NOT NULL OR address_digest IS NOT NULL`, backfill em Ruby no `up`); `app/services/privacy.rb` (`REMOVED`); `app/services/privacy/address_digest.rb`
- Modificar: `app/models/suppression.rb` (`REASONS` + `erasure`; validação; `before_validation` grava o resumo; `suppressed?`), `app/services/privacy/suppress.rb` (`find_or_create` busca por resumo), `app/serializers/suppression_serializer.rb` (`address: nil`, `anonymized: true` quando sem endereço), `app/controllers/api/v1/suppressions_controller.rb` (remover supressão sem endereço → 422 `erasure_locked`)
- Testes: `spec/services/privacy/address_digest_spec.rb`, `spec/models/suppression_spec.rb`, `spec/requests/api/v1/suppressions_spec.rb`

**Interfaces (produz):**
- `Privacy::AddressDigest.call(organization_id, channel, raw) → String|nil`: normaliza com `Suppression.normalize_address` e devolve `OpenSSL::HMAC.hexdigest("SHA256", key, "#{channel}:#{address}")`, com `key = Rails.application.key_generator.generate_key("suppression-digest:#{organization_id}", 32)`. Endereço inválido → `nil`.
- `Suppression.suppressed?(channel, address)` → verdadeiro se existe linha com `address` **ou** com `address_digest` do endereço.
- `Suppression#anonymized?` → `address.nil?`.

- [ ] **Passo 1: specs que falham.** `AddressDigest`: `" Ana@X.com "` e `"ana@x.com"` → mesmo resumo; `"(11) 98888-7777"` e `"+5511988887777"` no canal `whatsapp` → mesmo resumo; organizações diferentes → resumos diferentes (Foco 1). Modelo: supressão só com `address_digest` vale para `suppressed?`; sem os dois → inválida; criar com endereço grava o resumo. Request: `DELETE` de supressão anonimizada → 422 `erasure_locked` (`openapi: false`); a listagem devolve `address: null, anonymized: true`.
- [ ] **Passo 2:** rodar → FAIL. **Passo 3:** implementar. **Passo 4:** PASS; `bin/rails db:rollback && bin/rails db:migrate` sem diferença no schema; rubocop; OpenAPI.
- [ ] **Passo 5: commit** `Sprint 7: supressão guarda o resumo do endereço`.

### Task 2: Solicitações de titulares (registro, identidade, conclusão)

**Arquivos:**
- Criar: migration `create_privacy_requests`; `app/models/privacy_request.rb`; `app/policies/privacy_request_policy.rb`; `app/serializers/privacy_request_serializer.rb`; `app/controllers/api/v1/privacy_requests_controller.rb`; `app/services/privacy/save_request.rb`
- Modificar: `config/routes.rb`
- Testes: `spec/models/privacy_request_spec.rb`, `spec/requests/api/v1/privacy_requests_spec.rb`, `spec/factories/privacy.rb`

**Interfaces (produz):**
- `PrivacyRequest`: colunas do spec §1. `KINDS = %w[access information correction deletion opposition]`, `STATUSES = %w[open in_progress completed rejected]`, `CHANNELS = %w[email phone form other]`. `belongs_to :created_by, :completed_by, :identity_verified_by` (User, optional). `has_one_attached :report_html, :report_json`. `before_validation` calcula `due_on`. Escopos `pending` (`open in_progress`), `overdue` (`pending` e `due_on < hoje` no fuso). `#identity_verified?`, `#report_available?` (anexado e `report_expires_at` futuro). Validação: e-mail ou telefone obrigatório; `rejection_reason` obrigatório em `rejected`.
- Rotas sob `/api/v1`: `resources :privacy_requests, only: %i[index show create update]` com membros `post :verify_identity`, `post :complete`, `post :reject` (as das Tarefas 3–5 entram depois).
- `GET /privacy_requests?status=&kind=&overdue=1&page=` (ordem `due_on`), `POST` `{kind, subject_name, subject_email, subject_phone, received_at, received_via, notes}`, `PUT` (`notes`, `response`; só pendentes), `POST verify_identity` (grava quem e quando; idempotente), `POST complete {response}` (exige `identity_verified?`, senão 422 `identity_required`), `POST reject {rejection_reason}`.
- JSON: `{ id, kind, status, subject_name, subject_email, subject_phone, received_at, received_via, due_on, overdue, identity_verified_at, identity_verified_by: {id,name}|null, contact_ids, notes, response, rejection_reason, completed_at, completed_by, report_available, report_expires_at, created_at }`. `GET /me` (`organization`) ganha `privacy_requests_pending` quando a pessoa tem `privacy.manage`.
- Auditoria: `privacy_request.created`, `.identity_verified`, `.completed`, `.rejected` — `metadata` com `kind`, **sem** nome, e-mail ou telefone.

- [ ] **Passo 1: specs que falham.** Recebida em 2026-12-10 → `due_on` 2026-12-25; vencida aparece em `overdue=1`; admin cria → 201 e `AuditLog` sem o e-mail no `metadata`/`changeset`; `complete` sem identidade → 422 `identity_required`; `reject` sem motivo → 422; `sdr` → 403 (`openapi: false`); solicitação de outra organização → 404 (`openapi: false`).
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar. **Passo 4:** PASS + rubocop + OpenAPI.
- [ ] **Passo 5: commit** `Sprint 7: solicitações de titulares`.

### Task 3: Localizar o titular

**Arquivos:**
- Criar: `app/services/privacy/locate_subject.rb`
- Modificar: controller e rotas (`get :matches`, `put :contacts`), serializer de contato (`anonymized_at`)
- Testes: `spec/services/privacy/locate_subject_spec.rb`, `spec/requests/api/v1/privacy_requests_spec.rb`

**Interfaces:**
- Consome: `PrivacyRequest` (Tarefa 2).
- Produz: `Privacy::LocateSubject.call(email:, phone:) → Array<Hash>` (até 50), cada item `{ contact: Contact, matched_by: %w[email phone message], leads_count:, conversations_count:, meetings_count:, activities_count: }`. Procura contatos por `email` e `phone_e164`, e contatos de mensagens cujo `to_address`/`from_address` bate. Ignora contatos com `anonymized_at`. `suppressions_count` (pelo resumo) no envelope.
- `GET /privacy_requests/:id/matches` → `{ data: { contacts: [{ id, name, company, matched_by, leads_count, conversations_count, meetings_count, activities_count }], suppressions_count } }`. `PUT /privacy_requests/:id/contacts {contact_ids}` (só ids da organização e não anonimizados; senão 422) e muda para `in_progress`.

- [ ] **Passo 1: specs que falham.** Contato A com o e-mail e contato B só com o telefone → os dois, com `matched_by` certo (Foco 3); contato achado só por mensagem recebida → `matched_by: ["message"]`; contato de outra organização com o mesmo e-mail → fora; anonimizado → fora; `PUT contacts` com id de outra organização → 422 (`openapi: false`).
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar. **Passo 4:** PASS + rubocop + OpenAPI.
- [ ] **Passo 5: commit** `Sprint 7: localizar o titular`.

### Task 4: Anonimização

**Arquivos:**
- Criar: migration `add_anonymized_at_to_contacts`; `app/services/privacy/anonymize_subject.rb`
- Modificar: controller e rotas (`post :anonymize {confirmation}`); `app/policies/contact_policy.rb` (`update?`/`destroy?` falsos se anonimizado); `app/services/exports/generate.rb` (contatos anonimizados fora); `app/services/crm/destroy_record.rb` (contato excluído: `changeset: {}`); `app/models/cadence_enrollment.rb` (`STOP_REASONS` + `privacy`); `app/serializers/contact_serializer.rb` (`anonymized`); frontend da linha do tempo não muda (evento com `changeset {}` já renderiza)
- Testes: `spec/services/privacy/anonymize_subject_spec.rb`, `spec/requests/api/v1/privacy_requests_spec.rb`, `spec/policies/contact_policy_spec.rb`

**Interfaces:**
- Consome: `Privacy::AddressDigest` (Tarefa 1), `PrivacyRequest#contact_ids` (Tarefa 3).
- Produz: `Privacy::AnonymizeSubject.call(contacts:, request: nil) → Hash` de contagens por tabela (`contacts`, `leads`, `activities`, `meetings`, `conversations`, `messages`, `history_events`, `audit_logs`, `ai_requests`, `suppressions`). Tudo por `update_all`/`delete_all` (sem callbacks, sem `TracksHistory`), numa transação, na ordem do spec §2: supressões **antes** de limpar os endereços (cria `erasure` para e-mail e telefone/WhatsApp do contato e das mensagens quando não houver; converte as existentes para só resumo), depois o resto. Auditoria a limpar: `auditable` = contato, leads, supressões do titular. Grava `privacy_request.subject_anonymized` com as contagens. Contato já anonimizado → ignorado (contagem 0).
- `POST /privacy_requests/:id/anonymize {confirmation}`: exige `kind == "deletion"`, identidade conferida, `contact_ids` não vazio e `confirmation` igual ao nome do primeiro contato (sem diferenciar maiúsculas) → senão 422 (`identity_required`, `contacts_required`, `confirmation_mismatch`). Devolve as contagens.

- [ ] **Passo 1: specs que falham.**
  - Serviço, o teste-mestre: monta o titular com contato, consentimentos, tags, 2 leads com notas, atividades, reunião com notas, conversa com mensagens de entrada e saída, pedido de IA com resultado, histórico, auditoria de atualização e supressão em claro. Depois de anonimizar, percorre **todas** as colunas `string`/`text`/`jsonb`/`string[]` de todas as tabelas com `organization_id` (via `ActiveRecord::Base.connection.columns`) e não encontra o nome, o e-mail nem o telefone (`ILIKE`/`::text ILIKE`). Os leads continuam na mesma etapa e o `Analytics` do período devolve os mesmos números de antes.
  - `Suppression.suppressed?("email", email)` continua verdadeiro e a linha não tem endereço.
  - Rodar duas vezes → a segunda devolve tudo zero e não levanta (Foco 2). Dois contatos do mesmo titular → os dois anonimizados (Foco 3).
  - Contato anonimizado: `ContactPolicy#update?` falso; exportação de contatos não o inclui.
  - Request: confirmação errada → 422 `confirmation_mismatch`; tipo `access` → 422 (`openapi: false`).
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar. **Passo 4:** PASS + rubocop + OpenAPI.
- [ ] **Passo 5: commit** `Sprint 7: anonimização do titular`.

### Task 5: Relatório de acesso e oposição

**Arquivos:**
- Criar: `app/services/privacy/access_report.rb`, `app/views/privacy/access_report.html.erb`, `app/jobs/privacy/access_report_job.rb`
- Modificar: controller e rotas (`post :report`, `get :report_download` com `?file=html|json`, `post :suppress`)
- Testes: `spec/services/privacy/access_report_spec.rb`, `spec/requests/api/v1/privacy_requests_spec.rb`

**Interfaces:**
- Produz: `Privacy::AccessReport.call(request) → { json: String, html: String }`. JSON com `titular` (como se identificou), `gerado_em`, `organizacao` (nome), `contatos` (dados, base legal, origem, consentimentos, tags), `leads` (etapa, origem, datas), `atividades`, `reunioes`, `conversas` (mensagens com data, canal, direção, assunto, corpo), `supressoes` (canal, motivo, data) e `compartilhamento` (lista do spec §1: provedor de e-mail se houver conta SMTP, "Meta (WhatsApp)" se houver conta WhatsApp, "Anthropic (EUA) — IA" se a IA estiver ligada). HTML com as mesmas seções, CSS embutido e imprimível. Sem dados de outros contatos nem notas internas de usuários sobre outras pessoas.
- `POST report` (tipos `access`/`information`, identidade conferida, contatos marcados) → 202 e `Privacy::AccessReportJob.perform_later(org_id, request_id)`, que anexa os dois arquivos e grava `report_expires_at = 7.days.from_now`, auditando `privacy_request.report_generated`. `GET report_download?file=html|json` → arquivo (o parâmetro não se chama `format` para não brigar com o formato da requisição do Rails) (`send_data`, `Content-Disposition: attachment`) e `privacy_request.report_downloaded`; expirado → 410.
- `POST suppress` (tipo `opposition`, identidade conferida): `Privacy::Suppress.call(channel:, address:, reason: "manual", audit: true)` para e-mail, WhatsApp e ligação de cada endereço dos contatos marcados e dos endereços informados na solicitação → `{ suppressed: N }`, auditado como `privacy_request.subject_suppressed` (só a contagem).

- [ ] **Passo 1: specs que falham.** JSON com as seções e sem o e-mail de outro contato da mesma empresa; HTML contém o nome do titular e "Com quem compartilhamos"; relatório depois de 7 dias → 410 (`openapi: false`); oposição → supressões nos três canais e inscrição em cadência parada com `opted_out`.
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar. **Passo 4:** PASS + rubocop + OpenAPI.
- [ ] **Passo 5: commit** `Sprint 7: relatório de acesso e oposição do titular`.

### Task 6: Incidentes

**Arquivos:**
- Criar: migration `create_privacy_incidents`; `app/models/privacy_incident.rb`; policy, serializer, controller (`resources :privacy_incidents, only: %i[index show create update]`); `app/services/privacy/business_days.rb`
- Testes: `spec/services/privacy/business_days_spec.rb`, `spec/models/privacy_incident_spec.rb`, `spec/requests/api/v1/privacy_incidents_spec.rb`

**Interfaces (produz):**
- `PrivacyIncident`: colunas do spec §4. `CATEGORIES = %w[identification contact communications commercial credentials other]`, `RISK_LEVELS = %w[low relevant]`, `STATUSES = %w[open contained closed]`. `before_validation` calcula `notification_due_on` e grava `closed_at` ao fechar. `#notification_pending?` → risco relevante e (`anpd_notified_at` ou `subjects_notified_at`) nulo.
- `Privacy::BusinessDays.add(date, n) → Date` (pula sábado e domingo). O dia de partida é `detected_at` no fuso da organização.
- JSON: colunas + `notification_pending`, `created_by: {id,name}`. Auditoria `privacy_incident.created`, `.updated` (changeset), `.closed`.

- [ ] **Passo 1: specs que falham.** Sexta 2026-12-11 23:00 em São Paulo (sábado 02:00 UTC) → `notification_due_on` quarta 2026-12-16 (Foco 5); risco baixo → `notification_pending` falso; `sdr` → 403 e outra organização → 404 (`openapi: false`).
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar. **Passo 4:** PASS + rubocop + OpenAPI.
- [ ] **Passo 5: commit** `Sprint 7: registro de incidentes`.

### Task 7: Retenção

**Arquivos:**
- Criar: `app/services/privacy/retention/settings.rb`, `app/services/privacy/retention/rules.rb`, `app/jobs/privacy/retention_job.rb`, `app/jobs/privacy/retention_schedule_job.rb`, `app/controllers/api/v1/retention_settings_controller.rb` (`resource :retention_settings, only: %i[show update]`)
- Modificar: `config/schedule.yml` (`privacy_retention`, `0 3 * * *`, fila `low`), `app/models/cadence_enrollment.rb` se faltar o motivo `privacy`
- Testes: `spec/services/privacy/retention/rules_spec.rb`, `spec/jobs/privacy/retention_job_spec.rb`, `spec/requests/api/v1/retention_settings_spec.rb`

**Interfaces (produz):**
- `Privacy::Retention::Settings.new(organization)`: `#to_h`, `#update!(attrs, actor:)` (faixas das restrições globais; fora → `validation_failed`; ligar `inactive_contacts_months` exige `accept: true`, senão 422 `confirmation_required`; auditoria `privacy.retention_changed`).
- `Privacy::Retention::Rules.new(organization, now: Time.current)`: um método por regra que devolve a contagem e um `#preview → Hash` com as mesmas contagens sem gravar. Regras: `webhook_payloads`, `import_files`, `invitations`, `access_reports`, `audit_logs`, `closed_records` (solicitações e incidentes), `ai_results`, `message_bodies` (só conversas `closed` cuja última mensagem é mais antiga que o prazo; `body`/`subject` → `REMOVED`), `inactive_contacts` (sem lead em andamento e sem atividade, mensagem ou reunião no prazo; chama `AnonymizeSubject` em lotes de 200).
- `Privacy::RetentionJob < TenantJob` roda todas as regras e grava `privacy.retention_run` com as contagens. `Privacy::RetentionScheduleJob` (não é `TenantJob`) apaga sessões vencidas há 30 dias e enfileira um `RetentionJob` por organização com `status: "active"`.
- `GET /retention_settings` → `{ data: { ai_results_days, message_bodies_months, inactive_contacts_months, fixed: [{ key, label, period }], preview: {…} } }`. `PUT` com os três campos e `accept`.

- [ ] **Passo 1: specs que falham.** Para cada regra, um dado vencido e um dentro do prazo: só o vencido muda. O mesmo dado vencido em outra organização fica intacto. `preview` devolve as mesmas contagens que a execução seguinte. `inactive_contacts` desligado → nada; ligado com 12 meses → contato parado há 13 meses anonimizado e contato com lead em andamento intacto. `sdr` no `PUT` → 403 (`openapi: false`).
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar. **Passo 4:** PASS + rubocop + OpenAPI.
- [ ] **Passo 5: commit** `Sprint 7: retenção automática`.

### Task 8: Teste crítico 9 e isolamento

**Arquivos:**
- Criar: `spec/requests/critical/privacy_spec.rb`
- Modificar: spec de isolamento existente (acrescentar `privacy_requests` e `privacy_incidents`)

- [ ] **Passo 1:** escrever. Titular com campanha ativa → anonimizar → `Cadences::TickJob` não gera mensagem; resposta manual na conversa dele → 422; importar CSV com o mesmo e-mail e telefone → contato novo criado, inscrição numa campanha recusada por supressão nos três canais (Foco 4); totais de `/analytics` do período iguais antes e depois. Isolamento: organização B não lista, não vê, não anonimiza e não baixa relatório da A.
- [ ] **Passo 2:** rodar → se algo falhar, corrigir no código da tarefa dona. **Passo 3:** `bundle exec rspec` inteiro → PASS.
- [ ] **Passo 4: commit** `Sprint 7: teste crítico 9 (titular anonimizado não volta a receber)`.

### Task 9: Frontend — privacidade em abas e solicitações

**Arquivos:**
- Modificar: `src/features/privacy/PrivacySettingsPage.tsx` (vira o contêiner de abas; a lista atual vai para `SuppressionsTab.tsx`, mostrando "Endereço removido (titular anonimizado)" sem o botão de remover), `src/features/privacy/api.ts`, `src/app/router.tsx` (`privacidade/solicitacoes/:id`), `src/features/crm/pages/ContactDetailPage.tsx` (ação "Solicitação LGPD" com `privacy.manage`; contato anonimizado mostra só o selo e a situação), `src/features/tutorials/content.ts`, menu de `SettingsLayout` (contador de `privacy_requests_pending` ao lado de Privacidade, como o de não lidas da caixa de entrada)
- Criar: `src/features/privacy/RequestsTab.tsx`, `src/features/privacy/RequestFormDialog.tsx`, `src/features/privacy/PrivacyRequestPage.tsx`
- Testes: `src/features/privacy/PrivacyRequestPage.test.tsx`, `RequestsTab.test.tsx`

**Telas (vizinhas a copiar):** abas como `src/features/data/DataPage.tsx`, com a aba em `?aba=`; lista como `PrivacySettingsPage` atual; formulário como `ContactFormDialog`; página com passos como `LeadDetailPage` (cartões).
- Página da solicitação: cabeçalho (tipo, titular, prazo com "vence em N dias"/"atrasada") e quatro cartões: **Identidade** ("Marcar identidade conferida"); **Contatos localizados** (caixas de seleção, "Salvar seleção"); **Ação** conforme o tipo (Gerar relatório + downloads HTML/JSON; Abrir contato para correção; Anonimizar com diálogo "digite o nome do contato"; Bloquear contato em todos os canais); **Resposta** (texto + Concluir / Rejeitar com motivo). Cartões depois de Identidade ficam desativados até ela ser conferida.

- [ ] **Passo 1: testes que falham.** Ação desativada sem identidade; "Anonimizar" só habilita com o nome digitado igual; atrasada mostra o selo vermelho; anonimizada some da lista de supressões removíveis.
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar e escrever os tutoriais (privacidade e solicitação, 3–6 passos). **Passo 4:** lint, typecheck, vitest → PASS.
- [ ] **Passo 5: commit** `Sprint 7: tela de solicitações de titulares`.

### Task 10: Frontend — incidentes e retenção

**Arquivos:**
- Criar: `src/features/privacy/IncidentsTab.tsx`, `IncidentFormDialog.tsx`, `RetentionTab.tsx`
- Modificar: `src/features/privacy/api.ts`, `src/features/tutorials/content.ts`
- Testes: `IncidentsTab.test.tsx`, `RetentionTab.test.tsx`

- Incidentes: lista (título, detectado em, risco, situação, prazo em destaque se `notification_pending`) e diálogo de criar/editar com os campos do spec §4.
- Retenção: tabela dos prazos fixos (leitura) e formulário dos três configuráveis com interruptor + número; a prévia ("hoje, N contatos seriam anonimizados") aparece ao lado; ligar a anonimização abre o aviso de confirmação (vizinha: `AiSettingsPage`, que faz o mesmo com o aceite).

- [ ] **Passo 1: testes que falham.** Incidente relevante sem comunicação mostra o prazo; salvar a anonimização sem confirmar não envia `accept`. **Passo 2:** FAIL. **Passo 3:** implementar + tutoriais. **Passo 4:** lint, typecheck, vitest → PASS.
- [ ] **Passo 5: commit** `Sprint 7: telas de incidentes e retenção`.

### Task 11: Seeds, E2E e documentação

**Arquivos:**
- Modificar: `backend/db/seeds.rb` (6 solicitações em situações variadas, 1 atrasada; 2 incidentes, um relevante pendente; retenção padrão), `docs/SECURITY.md`, `docs/BUSINESS_RULES.md` (seção Privacidade), `docs/DATABASE.md`, `docs/DECISIONS.md` (ADRs: anonimização em vez de exclusão; HMAC da supressão; retenção fixa + configurável), `docs/API.md`, `docs/ROADMAP.md` (Sprint 7 dividida em 7.1–7.4, 7.1 entregue, teste crítico 9 na tabela)
- Criar: `e2e/privacy.spec.ts`, `docs/INCIDENT_RESPONSE.md`, `docs/RETENTION.md`

- [ ] **Passo 1:** E2E: admin abre a ficha do contato → "Solicitação LGPD" (acesso) → identidade → gera e baixa o relatório (download com o nome do contato) → nova solicitação de exclusão → anonimiza digitando o nome → ficha com o selo "Anonimizado" → incidente relevante com o prazo visível → aba Retenção mostra a prévia.
- [ ] **Passo 2:** `npx playwright test e2e/privacy.spec.ts` → PASS; seeds rodando do zero (`bin/rails db:reset`).
- [ ] **Passo 3:** documentos. `INCIDENT_RESPONSE.md`: papéis (responsável técnico, encarregado da plataforma, contato com a organização), triagem e classificação de risco, contenção, prazos (3 dias úteis, Res. CD/ANPD 15/2024), modelo de aviso às organizações, registro pós-incidente. `RETENTION.md`: tabela completa (fixos, configuráveis, exportações 24 h, backups pela infraestrutura).
- [ ] **Passo 4:** suíte completa (backend, frontend, E2E) → PASS.
- [ ] **Passo 5: commit** `Sprint 7: E2E, seeds e documentação da LGPD`.
