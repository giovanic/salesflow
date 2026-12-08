# Sprint 4 — Comunicações: plano de implementação

> **Para agentes:** SUB-SKILL OBRIGATÓRIA: use superpowers:subagent-driven-development (recomendado) ou superpowers:executing-plans para executar este plano tarefa a tarefa. Os passos usam caixas (`- [ ]`) para acompanhamento.

**Objetivo:** integrações de e-mail e WhatsApp, consentimento e supressão, envio idempotente com outbox, webhooks, cadências, campanhas com motor de passos e interrupções, caixa de entrada e registro de ligações.

**Arquitetura:** monólito Rails (ADR-001). Domínios em `app/services/{channels,privacy,messaging,webhooks,cadences,campaigns,inbox}`; adaptadores de provedor em `app/adapters/channels/*` com uma interface comum; jobs `TenantJob` nas filas `communications` e `webhooks`; tarefas periódicas pelo `sidekiq-cron`. A tabela `messages` é o outbox. SPA React com uma pasta por feature.

**Stack:** Rails 8.1, PostgreSQL 16, Sidekiq 8 + sidekiq-cron, `mail` e `net-imap` (já no bundle), `Net::HTTP`; React 19, TanStack Query, Vitest, Playwright.

**Spec:** [docs/superpowers/specs/2026-12-07-sprint-4-communications-design.md](../specs/2026-12-07-sprint-4-communications-design.md). Leia o spec antes de cada tarefa; este plano não repete as regras de lá.

## Restrições globais

- Toda tabela nova: `id: :uuid`, `organization_id NOT NULL` (FK `on_delete: :cascade`), índice único `(organization_id, id)`, índices começando por `organization_id`, FK composta `(organization_id, x_id) → x(organization_id, id)` para referências da organização (modelo: `db/migrate/*_create_meetings.rb`), check constraints para enums, migrations reversíveis.
- Modelos com `acts_as_tenant :organization`; serviços `ApplicationService`; erros `ApplicationError::{Forbidden,Conflict,BusinessRule}`; JSON pelos helpers de `docs/API.md` (`render_data`, `paginate`); registro de outra organização → 404.
- Nenhuma permissão nova. Usar `integrations.manage`, `privacy.manage`, `campaigns.read`, `campaigns.manage`, `inbox.read`, `inbox.reply`, `contacts.manage`, `leads.*`.
- Jobs de organização herdam `TenantJob` (1º argumento `organization_id`). Filas: `communications` (envio, passos, IMAP), `webhooks`, `low` (varreduras).
- Credenciais com `encrypts`; nunca no JSON, na auditoria nem no log (`filter_parameter_logging`: acrescentar `access_token`, `app_secret`, `smtp_password`, `imap_password`, `credentials`).
- Adaptadores sem chamada real nos testes: `Net::HTTP` contra stub (`allow(Net::HTTP).to receive(:start)` ou servidor `WEBrick`-like de teste em `spec/support/fake_http.rb`); SMTP/IMAP com dublês das classes `Net::SMTP`/`Net::IMAP`.
- Request specs geram a OpenAPI; negativos/isolamento com `openapi: false`. Ao fim de cada tarefa de backend que mude a API: `OPENAPI=1 bundle exec rspec spec/requests` e commitar `backend/doc/openapi.yaml`.
- Testes no worktree com banco próprio: `export TEST_ENV_NUMBER=_s4` antes de `bundle exec rspec`.
- Frontend: só `src/components/ui` + Tailwind (ADR-009), markup copiado da tela vizinha indicada; textos pt-BR. Antes do commit: `npm run lint && npm run typecheck && npx vitest run`.
- Backend antes do commit: `bundle exec rubocop` e os specs da tarefa. Commits em português terminando com `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Foco da revisão

1. **Corrida resposta × envio:** a resposta chega depois de a mensagem ficar `queued` e antes da entrega → a entrega trava a inscrição, vê `stopped` e cancela. Teste na Tarefa 7.
2. **Webhook fora de ordem:** `read` chega antes de `delivered` → a mensagem fica `read`; `delivered` atrasado não rebaixa. Teste na Tarefa 4.
3. **Passo vencido fora da janela / campanha retomada depois de dias:** não dispara em rajada; sai na próxima abertura da janela no fuso da organização (sexta 20h → segunda 9h). Teste na Tarefa 7.
4. **Contato com o mesmo telefone em formatos diferentes** (`(11) 98888-7777`, `+55 11 988887777`, `11988887777`) → mesmo `phone_e164`, a supressão e o casamento do WhatsApp recebido valem para todos. Teste na Tarefa 2.
5. **Processo morre com mensagem em `sending`:** a varredura devolve para `queued` depois de 10 min e ela sai uma vez. Teste na Tarefa 3.

---

### Task 1: Integrações (backend)

**Arquivos:**
- Modificar: `backend/Gemfile` (`gem "sidekiq-cron", "~> 2.4"`), `config/application.rb` (chaves de criptografia de exemplo quando `Rails.env.local?` e a variável não existe), `config/initializers/filter_parameter_logging.rb`
- Criar: migration `create_channel_accounts`; `app/models/channel_account.rb`
- Criar: `app/adapters/channels/result.rb`, `app/adapters/channels/errors.rb`, `app/adapters/channels/http_client.rb`, `app/adapters/channels/registry.rb`, `app/adapters/channels/sandbox.rb`, `app/adapters/channels/smtp_imap.rb`, `app/adapters/channels/whatsapp_cloud.rb` (só `test_connection` nesta tarefa)
- Criar: `app/policies/channel_account_policy.rb`, `app/services/channels/save_account.rb`, `app/services/channels/test_connection.rb`, `app/serializers/channel_account_serializer.rb`, `app/controllers/api/v1/channel_accounts_controller.rb`; rota `resources :channel_accounts, only: %i[index show create update destroy] { post :test, on: :member }`
- Testes: `spec/models/channel_account_spec.rb`, `spec/requests/api/v1/channel_accounts_spec.rb`, `spec/adapters/channels/*_spec.rb`, `spec/factories/communications.rb`, `spec/support/fake_http.rb`

**Interfaces (produz):**
- `ChannelAccount`: `channel`, `provider`, `name`, `user_id`, `default`, `status`, `status_message`, `daily_limit`, `settings` (jsonb), `credentials` (`encrypts`, `serialize :credentials, coder: JSON`), `webhook_token`, `verify_token`, `imap_last_uid`, `last_checked_at`. Escopos `active`, `email`, `whatsapp`. `ChannelAccount.sender_for(channel:, user:)` → caixa ativa de `user` no canal, senão a padrão ativa, senão `nil`. `#adapter` → `Channels::Registry.for(self)`.
- `Channels::Errors`: `Transient`, `Permanent(code)`, `AuthFailed` (todas `< Channels::Errors::Base`).
- `Channels::Result = Data.define(:provider_message_id, :email_message_id)`.
- Interface do adaptador: `test_connection → true` (ou levanta `Errors::*`), `deliver(message) → Result`, `sync_templates → Array<Hash>` (só WhatsApp).
- JSON: `{ id, channel, provider, name, user: {id,name}|null, default, status, status_message, daily_limit, settings, has_credentials, webhook_url|null, verify_token|null, last_checked_at, created_at }`.

- [ ] **Passo 1: specs que falham.** Modelo: uma padrão por canal (marcar outra desmarca a anterior), uma caixa por pessoa e canal, `credentials` não aparece no banco em claro (`ChannelAccount.connection.select_value("select credentials …")` não contém a senha). Request: admin cria `smtp_imap` com `smtp_password` → 201, JSON sem senha e com `has_credentials: true`; `PATCH` sem senha mantém a anterior; `POST /test` com o adaptador falhando por `AuthFailed` → `status: "error"`; `sdr` → 403 (`openapi: false`); conta de outra organização → 404 (`openapi: false`); auditoria `channel_account.created` sem credenciais no changeset.
- [ ] **Passo 2:** `bundle exec rspec spec/models/channel_account_spec.rb spec/requests/api/v1/channel_accounts_spec.rb` → FAIL.
- [ ] **Passo 3:** gem, migration (índices únicos parciais: `(organization_id, channel) WHERE default`, `(organization_id, channel, user_id) WHERE user_id IS NOT NULL`, `webhook_token` único global), modelo, adaptadores, policy, serviços, controller. `SaveAccount` aceita `smtp_password`, `imap_password`, `access_token`, `app_secret` e os mescla em `credentials` só quando presentes. `TestConnection`: sucesso → `active` e `status_message: nil`; `AuthFailed`/`Permanent`/`Transient` → `error` com a mensagem.
- [ ] **Passo 4:** specs → PASS; `bin/rails db:rollback && bin/rails db:migrate` sem diferença no schema; rubocop; OpenAPI.
- [ ] **Passo 5: commit** `Sprint 4: integrações de canal (contas, credenciais e teste de conexão)`.

### Task 2: Consentimento e supressão (backend)

**Arquivos:**
- Criar: migration `create_privacy_tables` (`contact_consents`, `suppressions`, `contacts.phone_e164` + índice `(organization_id, phone_e164)` + backfill)
- Criar: `app/models/contact_consent.rb`, `app/models/suppression.rb`, `app/services/privacy/phone.rb`, `app/services/privacy/eligibility.rb`, `app/services/privacy/record_consent.rb`, `app/services/privacy/suppress.rb`, `app/services/privacy/unsubscribe_token.rb`, `app/services/privacy/unsubscribe.rb`
- Criar: `app/policies/suppression_policy.rb`, `app/serializers/{contact_consent,suppression}_serializer.rb`, `app/controllers/api/v1/suppressions_controller.rb` (`index create destroy`), `app/controllers/api/v1/contact_consents_controller.rb` (`PUT /contacts/:contact_id/consents/:channel`), `app/controllers/api/v1/unsubscribes_controller.rb` (`GET`/`POST /unsubscribe/:token`, sem sessão)
- Modificar: `app/models/contact.rb` (`normalizes`/`before_validation` do `phone_e164`, `has_many :consents`), `app/serializers/contact_serializer.rb` (`consents: { email:, whatsapp:, phone: }` com `status`, `source`, `recorded_at`, e `suppressed: { email: bool, whatsapp: bool, phone: bool }`)
- Testes: `spec/services/privacy/phone_spec.rb`, `spec/services/privacy/eligibility_spec.rb`, `spec/requests/api/v1/suppressions_spec.rb`, `spec/requests/api/v1/unsubscribes_spec.rb`, `spec/requests/api/v1/contact_consents_spec.rb`

**Interfaces (produz):**
- `Privacy::Phone.e164(raw, default_country: "55") → String|nil` (`"(11) 98888-7777"` → `"+5511988887777"`; menos de 10 dígitos → `nil`).
- `Privacy::Eligibility.check(contact:, channel:) → Privacy::Eligibility::Verdict` (`Data.define(:ok, :reason, :address)`; razões: `no_address`, `suppressed`, `opted_out`, `no_consent`). `channel` ∈ `email whatsapp phone`.
- `Privacy::Suppress.call(channel:, address:, reason:, source_message: nil, notes: nil) → Suppression` (idempotente; também grava `opted_out` no consentimento de todo contato com aquele endereço e chama `Cadences::Interrupt.for_contacts(contacts, reason: "opted_out")` **se a constante existir** — a Tarefa 7 a cria; até lá, `defined?` evita o erro).
- `Privacy::UnsubscribeToken.generate(message) → String`, `.resolve(token) → Message|nil` (`ActiveSupport::MessageVerifier` com `Rails.application.key_generator.generate_key("unsubscribe")`; payload `[organization_id, message_id]`). Na Tarefa 2 os testes usam um `Message` criado pela factory — **criar a migration de `messages` aqui seria cedo**: em vez disso, o token aceita também `[organization_id, "contact", contact_id, channel]` (`generate_for_contact(contact, channel)`), e a Tarefa 3 acrescenta o caminho por mensagem.
- Rotas públicas: `GET /api/v1/unsubscribe/:token` → `{ data: { organization_name, channel, masked_address, already: bool } }`; `POST` → 200 idempotente. Token inválido → 404.

- [ ] **Passo 1: specs que falham:** `Phone.e164` para os três formatos do Foco 4 → mesmo valor; `Eligibility`: e-mail ok com `legitimate_interest`; WhatsApp sem `opted_in` → `no_consent`; endereço suprimido → `suppressed` mesmo para **outro contato** com o mesmo e-mail (contato excluído e recriado); request: `POST /unsubscribe/:token` duas vezes → uma `Suppression`; `privacy.manage` lista/inclui/remove (remover exige `reason`, auditado `suppression.removed`); `sdr` → 403 na lista (`openapi: false`); `PUT /contacts/:id/consents/whatsapp` com `status: "opted_in", source: "Formulário do site"` → 200 e evento no histórico do contato.
- [ ] **Passo 2:** rodar → FAIL. **Passo 3:** implementar. **Passo 4:** PASS + rubocop + OpenAPI.
- [ ] **Passo 5: commit** `Sprint 4: consentimento por canal, supressão e descadastro`.

### Task 3: Mensagens, conversas e envio (outbox)

**Arquivos:**
- Criar: migration `create_messaging` (`conversations`, `messages`); `app/models/conversation.rb`, `app/models/message.rb`
- Criar: `app/services/messaging/enqueue.rb`, `app/services/messaging/deliver.rb`, `app/services/messaging/record_inbound.rb`, `app/services/messaging/email_builder.rb`, `app/jobs/deliver_message_job.rb`, `app/jobs/communications/sweep_job.rb` (não é `TenantJob`: varre todas as organizações e enfileira `TenantJob`s), `config/schedule.yml` + `config/initializers/sidekiq.rb` (carrega o schedule no servidor)
- Modificar: `app/adapters/channels/sandbox.rb` e `smtp_imap.rb` (`deliver` de e-mail), `app/services/privacy/unsubscribe_token.rb` (token por mensagem)
- Testes: `spec/services/messaging/deliver_spec.rb`, `spec/services/messaging/record_inbound_spec.rb`, `spec/jobs/communications/sweep_job_spec.rb`, `spec/services/messaging/email_builder_spec.rb`

**Interfaces (produz):**
- `Messaging::Enqueue.call(contact:, lead:, channel:, account:, body:, subject: nil, template: nil, step_run: nil, sent_by: nil, in_reply_to: nil, idempotency_key:) → Message` — cria/acha a `Conversation`, grava `queued` e `after_commit` enfileira `DeliverMessageJob.perform_later(org_id, message_id)`. Mesma `idempotency_key` → devolve a existente.
- `Messaging::Deliver.call(message:) → Message` — algoritmo do spec §3 (reivindicar, revalidar, entregar, classificar falha). Hook de revalidação da inscrição: `message.step_run&.enrollment` com `lock!`; se `!active?` → `canceled` (`error_code: "enrollment_stopped"`). Esperas: `RETRY_DELAYS = [1, 5, 15, 60, 180].map(&:minutes)`.
- `Messaging::RecordInbound.call(account:, channel:, from_address:, body:, subject: nil, external_id:, email_message_id: nil, in_reply_to: nil, references: [], received_at:) → Message|nil` — casa conversa (por `in_reply_to`/`references` → `messages.email_message_id`; senão contato por e-mail ou `phone_e164`); `nil` quando não casa; dedupe por `(channel_account_id, provider_message_id)`; atualiza conversa e `leads.last_activity_at`. Ponto de extensão: chama `Cadences::Interrupt.for_contacts([contact], reason: "replied")` se definido.
- `Messaging::EmailBuilder.build(message) → Mail::Message` — `Message-ID` `<#{message.id}@#{domínio do remetente}>`, `In-Reply-To`/`References`, texto + HTML, rodapé `"Não quer mais receber estes e-mails? Descadastre-se: #{url}"`, cabeçalhos `List-Unsubscribe: <#{api_url}>, <mailto:…?subject=unsubscribe>` e `List-Unsubscribe-Post: List-Unsubscribe=One-Click`. URL pública: `"#{Rails.configuration.x.app_url}/descadastro/#{token}"`.
- Sandbox de e-mail entrega por `ActionMailer::Base.wrap_delivery_behavior!`-compatível: `Mail::Message#delivery_method(*ActionMailer::Base.delivery_methods-padrão)` — em teste, `ActionMailer::Base.deliveries` recebe a mensagem.

- [ ] **Passo 1: specs que falham:**
  - `"entrega uma vez mesmo com dois jobs"`: duas chamadas a `Deliver` → adaptador chamado uma vez.
  - `"falha temporária re-tenta e desiste na sexta"` (teste crítico 6): `Transient` → `queued`, `attempts` 1..5, `next_attempt_at` = +1, +5, +15, +60, +180 min; a sexta → `failed`.
  - `"falha permanente não re-tenta"`; `"credencial recusada põe a conta em error e segura a mensagem"` (`attempts` não sobe; a varredura ignora conta em `error`).
  - `"descadastrado entre enfileirar e entregar → canceled"` (teste crítico 3).
  - Varredura: `queued` vencida é reenfileirada; `sending` com `updated_at` de 11 min atrás volta a `queued` (Foco 5); limite diário estourado → `next_attempt_at` no início do dia seguinte no fuso da organização.
  - `RecordInbound`: o mesmo `external_id` duas vezes → uma mensagem (teste crítico 5); casa por `In-Reply-To`.
  - `EmailBuilder`: cabeçalhos de descadastro presentes; rodapé com a URL.
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar. **Passo 4:** PASS + rubocop.
- [ ] **Passo 5: commit** `Sprint 4: mensagens, conversas e envio com outbox`.

### Task 4: WhatsApp Cloud API e webhooks

**Arquivos:**
- Criar: migration `create_webhook_events`; `app/models/webhook_event.rb`; `app/controllers/webhooks/whatsapp_controller.rb` (herda `ActionController::API`, sem sessão; `rate_limit to: 600, within: 1.minute`); rotas `get/post "webhooks/whatsapp/:token"`
- Criar: `app/services/webhooks/whatsapp_ingest.rb` (assinatura + quebra em eventos + `insert_all … unique_by`), `app/services/webhooks/whatsapp_process.rb`, `app/jobs/process_webhook_event_job.rb`
- Modificar: `app/adapters/channels/whatsapp_cloud.rb` (`deliver` com modelo ou texto; `sync_templates`), `Messaging::Deliver` (WhatsApp texto livre só com `conversation.last_inbound_at > 24.hours.ago`, senão `Permanent("outside_window")`), `Communications::SweepJob` (reprocessa `webhook_events` `pending` com mais de 2 min), `ChannelAccountsController` (`post :sync_templates, on: :member`)
- Testes: `spec/requests/webhooks/whatsapp_spec.rb`, `spec/services/webhooks/whatsapp_process_spec.rb`, `spec/adapters/channels/whatsapp_cloud_spec.rb`

**Interfaces:**
- Consome: `Messaging::RecordInbound`, `Privacy::Suppress`, `Messaging::Enqueue`.
- Produz: `WebhookEvent` (`external_id` = `"#{wamid}:#{status}"` para status, `wamid` para mensagem recebida); `Webhooks::WhatsappIngest.call(account:, raw_body:, signature:) → Integer` (eventos novos) ou levanta `Webhooks::InvalidSignature`.
- Ordem de status: `STATUS_RANK = { "queued" => 0, "sending" => 1, "sent" => 2, "delivered" => 3, "read" => 4 }`; `failed` só se ainda não `delivered`/`read`.
- Palavras de saída: `OPT_OUT_WORDS = %w[sair parar stop cancelar descadastrar]` comparadas com `I18n.transliterate(body.strip.downcase)`; resposta automática `"Pronto, você não vai mais receber mensagens nossas por aqui."`.

- [ ] **Passo 1: specs que falham:** verificação `GET` com `hub.verify_token` certo → devolve `hub.challenge`; errado → 403; `POST` com assinatura inválida → 401 e nenhum `WebhookEvent`; o mesmo `POST` duas vezes → um evento por item (teste crítico 5); `read` antes de `delivered` → fica `read` (Foco 2); mensagem recebida de `+55 11 98888-7777` casa contato com `phone` `(11) 98888-7777`; "Sair" → `Suppression` `whatsapp_opt_out` e resposta automática enfileirada; token de conta de outra organização não grava na organização errada (`openapi: false`); `deliver` com modelo monta `{"messaging_product":"whatsapp","to":…,"type":"template","template":{"name":…,"language":{"code":…},"components":[{"type":"body","parameters":[{"type":"text","text":…}]}]}}`; HTTP 401 → `AuthFailed`, 400 com `code 131026` → `Permanent`, 500/timeout → `Transient`.
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar. **Passo 4:** PASS + rubocop + OpenAPI.
- [ ] **Passo 5: commit** `Sprint 4: WhatsApp Cloud API e webhooks idempotentes`.

### Task 5: E-mail recebido (IMAP) e bounces

**Arquivos:**
- Criar: `app/jobs/communications/imap_poll_job.rb` (`TenantJob`, fila `communications`), `app/services/messaging/imap_fetch.rb`, `app/services/messaging/bounce_parser.rb`
- Modificar: `Communications::SweepJob` (enfileira `ImapPollJob` para cada conta `smtp_imap` ativa — a cada minuto), `app/adapters/channels/smtp_imap.rb` (`fetch_since(uid, limit: 100) → [[uid, raw]]`)
- Testes: `spec/services/messaging/imap_fetch_spec.rb`, `spec/services/messaging/bounce_parser_spec.rb` (fixtures `.eml` em `spec/fixtures/emails/`)

**Interfaces:**
- `Messaging::BounceParser.parse(mail) → { permanent: bool, original_message_id: String }|nil`.
- `Messaging::ImapFetch.call(account:)` — avança `imap_last_uid` só depois de gravar; resposta → `RecordInbound`; bounce permanente → mensagem original `bounced` + `Privacy::Suppress(reason: "bounced")` + interrupção `bounced` (se `Cadences::Interrupt` definido).

- [ ] **Passo 1: specs que falham:** resposta com `In-Reply-To` nosso → mensagem `received` na conversa; o mesmo UID lido de novo (falha antes de avançar o ponteiro) → nada duplicado; DSN `5.1.1` → `bounced` + supressão; DSN `4.2.2` → nada; e-mail de quem não é contato → ignorado.
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar. **Passo 4:** PASS + rubocop.
- [ ] **Passo 5: commit** `Sprint 4: leitura de respostas e bounces por IMAP`.

### Task 6: Cadências (backend)

**Arquivos:**
- Criar: migration `create_cadences` (`cadences`, `cadence_steps`); `app/models/cadence.rb`, `app/models/cadence_step.rb`
- Criar: `app/services/cadences/template.rb`, `app/services/cadences/save.rb`, `app/services/cadences/duplicate.rb`, `app/services/cadences/send_window.rb`, `app/policies/cadence_policy.rb`, `app/serializers/cadence_serializer.rb`, `app/controllers/api/v1/cadences_controller.rb` (`index show create update destroy`, `post :duplicate`, `post :preview`)
- Testes: `spec/services/cadences/template_spec.rb`, `spec/services/cadences/send_window_spec.rb`, `spec/requests/api/v1/cadences_spec.rb`

**Interfaces (produz):**
- `Cadences::Template::VARIABLES = %w[contato.nome contato.primeiro_nome contato.cargo empresa.nome remetente.nome remetente.assinatura]`; `.render(text, contact:, sender:) → String`; `.unknown_variables(text) → Array<String>`.
- `Cadences::SendWindow.new(cadence, timezone).next_open_at(time) → Time` (o próprio `time` se dentro da janela).
- `Cadences::Save.call(cadence:, attributes:)` — `steps: [{ id?, kind, wait_minutes, subject, body, template_name, template_language, template_params, reply_in_thread }]` substitui a lista na ordem recebida; levanta `BusinessRule` "A cadência está em uso por campanha iniciada; duplique para mudar os passos" se `cadence.locked?` e os passos mudaram.
- `Cadence#locked?` → existe campanha com `started_at` (a coluna vem na Tarefa 7; até lá `false` via `respond_to?`). Na Tarefa 7, trocar por consulta direta.
- JSON: `{ id, name, description, status, send_days, send_start_minute, send_end_minute, stop_on_meeting, locked, steps: [{ id, position, kind, wait_minutes, subject, body, template_name, template_language, template_params, reply_in_thread }], campaigns_count, created_at, updated_at }`.

- [ ] **Passo 1: specs que falham:** `render("Oi {{contato.primeiro_nome|tudo bem}}")` com contato "Ana Souza" → `"Oi Ana"`, sem nome → `"Oi tudo bem"`; `{{contato.idade}}` → 422 ao salvar com a variável no erro; janela seg–sex 9–18 em São Paulo: sexta 20h → segunda 9h; sábado 10h → segunda 9h; quarta 10h → a mesma; passo de WhatsApp sem `template_name` → 422; `sdr` (só `campaigns.read`) lista e vê (200) mas não cria (403, `openapi: false`); outra organização → 404 (`openapi: false`); `preview` com `lead_id` devolve os passos renderizados.
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar. **Passo 4:** PASS + rubocop + OpenAPI.
- [ ] **Passo 5: commit** `Sprint 4: cadências com passos, variáveis e janela de envio`.

### Task 7: Campanhas, inscrições, motor e interrupções

**Arquivos:**
- Criar: migration `create_campaigns` (`campaigns`, `cadence_enrollments` com índice único parcial `(organization_id, lead_id) WHERE status IN ('active','paused')`, `cadence_step_runs` único `(enrollment_id, step_id)`, `activities.cadence_step_run_id` opcional); modelos `Campaign`, `CadenceEnrollment`, `CadenceStepRun`
- Criar: `app/services/campaigns/{save,change_status,add_leads,stats}.rb`, `app/services/cadences/{tick,run_enrollment,interrupt,resume_after_task}.rb`, `app/jobs/run_enrollment_job.rb`, `app/jobs/cadences/tick_job.rb` (varre todas as organizações)
- Criar: `app/policies/campaign_policy.rb`, `app/serializers/{campaign,cadence_enrollment}_serializer.rb`, `app/controllers/api/v1/campaigns_controller.rb` (`index show create update`, `post :status`, `post :preview_leads`, `post :add_leads`, `get :stats`), `app/controllers/api/v1/cadence_enrollments_controller.rb` (`index` com `campaign_id`/`lead_id`, `post :status`)
- Modificar: `Meeting` (`after_create_commit` → `Interrupt.for_lead(lead, reason: "meeting_booked")` se a cadência tem `stop_on_meeting`), `Lead` (`after_update` em etapa convertida/descartada → `lead_closed`), `Activity` (conclusão de tarefa com `cadence_step_run_id` → `Cadences::ResumeAfterTask`), `config/schedule.yml` (tick a cada minuto), `Cadence#locked?`
- Testes: `spec/services/cadences/run_enrollment_spec.rb`, `spec/services/cadences/interrupt_spec.rb`, `spec/services/campaigns/add_leads_spec.rb`, `spec/services/campaigns/stats_spec.rb`, `spec/requests/api/v1/campaigns_spec.rb`, `spec/requests/critical/communications_spec.rb` (testes críticos 3–6 de ponta a ponta)

**Interfaces (produz):**
- `Campaigns::AddLeads.call(campaign:, lead_ids:, context:, dry_run:) → { added: Integer, skipped: { reason => [lead_id…] } }` — razões `already_enrolled`, `lead_closed`, `no_contact`, `not_eligible`; limite 500 (`BusinessRule`); lead fora do `LeadPolicy::Scope` → 404 do lote todo.
- `Cadences::RunEnrollment.call(enrollment:)`; `Cadences::Interrupt.for_lead(lead, reason:)`, `.for_contacts(contacts, reason:)`, `.call(enrollment:, reason:, by: nil)`; `Cadences::Tick.call(now: Time.current) → Integer`.
- Idempotency key da mensagem de passo: `"step_run:#{step_run.id}"`.
- Histórico do lead: `cadence_enrolled` (`metadata: { campaign_id }`), `cadence_stopped` (`metadata: { campaign_id, reason }`), `cadence_completed`.
- `Campaigns::Stats.call(campaign) → { enrolled, by_status: {…}, stop_reasons: {…}, messages: { email: { sent, delivered, failed, bounced }, whatsapp: {…} }, replied, reply_rate, meetings_booked, converted, opted_out }`.

- [ ] **Passo 1: specs que falham:**
  - `"executa o passo uma vez mesmo com dois jobs"` (crítico 5) → um `CadenceStepRun`, uma `Message`.
  - `"resposta interrompe a sequência"` (crítico 4): inscrição com e-mail (0) + e-mail (+2 dias); `RecordInbound` do contato → `stopped`/`replied`; `Tick` dois dias depois não cria mensagem.
  - `"resposta entre enfileirar e entregar cancela a mensagem"` (Foco 1).
  - `"descadastro bloqueia o passo seguinte e o reimportado"` (crítico 3): `POST /unsubscribe/:token` → inscrição `opted_out`; contato excluído e recriado com o mesmo e-mail, adicionado a outra campanha → prévia com `not_eligible`.
  - `"falha permanente segue para o próximo passo"` (crítico 6).
  - Janela: passo vencido sexta 20h → `next_run_at` segunda 9h (Foco 3); campanha pausada três dias e retomada → um passo só, no próximo horário.
  - Passo de ligação cria tarefa para o dono com o número e fica `waiting`; concluir a tarefa agenda o próximo a partir da conclusão.
  - Reunião criada → `meeting_booked`; lead para etapa `won` pelo quadro → `lead_closed`.
  - Prévia de 3 leads: 1 entra, 1 `already_enrolled`, 1 `lead_closed`; 501 leads → 422.
  - `sdr` não cria campanha (403) e só vê inscrições de leads que vê; isolamento 404 (`openapi: false`).
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar; remover os `defined?(Cadences::Interrupt)` das Tarefas 2, 3 e 5 (chamar direto). **Passo 4:** PASS + suíte inteira + rubocop + OpenAPI.
- [ ] **Passo 5: commit** `Sprint 4: campanhas, motor de cadência e interrupções`.

### Task 8: Caixa de entrada e ligações (backend)

**Arquivos:**
- Criar: `app/policies/conversation_policy.rb`, `app/serializers/{conversation,message}_serializer.rb`, `app/controllers/api/v1/conversations_controller.rb` (`index show`, `post :reply`, `post :status`, `post :simulate` só sandbox), `app/services/inbox/reply.rb`, `app/services/inbox/simulate.rb`, `app/services/crm/log_call.rb`; rota `post "leads/:lead_id/calls"` → `activities#log_call`
- Modificar: `app/serializers/me_serializer.rb` (`inbox_unread: Integer` quando tem `inbox.read`)
- Testes: `spec/requests/api/v1/conversations_spec.rb`, `spec/requests/api/v1/calls_spec.rb`

**Interfaces (produz):**
- `GET /conversations?scope=mine|all&channel=&status=open|closed&unread=1` → `[{ id, channel, status, unread_count, last_message_at, last_inbound_at, contact: {id,name}, lead: {id,name}|null, preview, can_reply }]`; `GET /conversations/:id` → conversa + `messages: [{ id, direction, status, subject, body, sent_by, error_message, created_at, sent_at, delivered_at, read_at, received_at }]` e zera `unread_count`.
- `POST /conversations/:id/reply` `{ body, subject?, template_name?, template_params? }`; `POST /conversations/:id/simulate` `{ event: "reply"|"delivered"|"failed", body? }`.
- `Crm::LogCall.call(lead:, outcome:, notes:, task_id: nil)` — `outcome` ∈ `answered no_answer voicemail wrong_number do_not_call`; cria `Activity` `call`; conclui a tarefa; `do_not_call` → `Privacy::Suppress(channel: "phone", reason: "unsubscribed")`.

- [ ] **Passo 1: specs que falham:** SDR vê só conversas dos próprios leads; gestor (`leads.read_all`) vê todas; abrir zera não lidas; responder e-mail sai com `In-Reply-To` da última recebida; WhatsApp texto 25 h depois da última recebida → 422 `outside_window`; responder a descadastrado → 422; `executive` (só `inbox.read`) → 403 ao responder (`openapi: false`); `simulate` em conta não sandbox → 404 (`openapi: false`); `simulate reply` interrompe a inscrição; `log_call` com `do_not_call` → supressão do telefone e inscrição `opted_out`; isolamento 404.
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar. **Passo 4:** PASS + rubocop + OpenAPI.
- [ ] **Passo 5: commit** `Sprint 4: caixa de entrada e registro de ligações`.

### Task 9: Telas de integrações, privacidade e consentimento

**Arquivos:**
- Criar: `frontend/src/features/integrations/{api.ts,IntegrationsPage.tsx,EmailAccountDialog.tsx,WhatsappAccountDialog.tsx,IntegrationsPage.test.tsx}` (markup de `features/teams`), `frontend/src/features/privacy/{api.ts,PrivacySettingsPage.tsx,PrivacySettingsPage.test.tsx}` (markup de `features/audit/AuditLogPage.tsx`), `frontend/src/features/crm/components/ContactConsentCard.tsx`
- Modificar: `app/navigation.ts` (tira `sprint: 4` de Integrações; `settingsNavigation` ganha "Privacidade e descadastros" com `privacy.manage`), `app/router.tsx`, página de contato (inclui o cartão), `lib/types.ts`

- [ ] **Passo 1: testes que falham:** a página lista contas com situação e "Testar conexão" chama `POST /channel_accounts/:id/test`; o diálogo de e-mail não reenvia a senha vazia ao editar; o diálogo de WhatsApp mostra a URL do webhook e o token de verificação depois de salvar; a tela de privacidade exige motivo para remover.
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar. **Passo 4:** `npm run lint && npm run typecheck && npx vitest run` → PASS.
- [ ] **Passo 5: commit** `Sprint 4: telas de integrações, privacidade e consentimento`.

### Task 10: Telas de cadências

**Arquivos:**
- Criar: `frontend/src/features/cadences/{api.ts,labels.ts,CadencesPage.tsx,CadenceEditorPage.tsx,StepDialog.tsx,SendWindowFields.tsx,CadenceEditorPage.test.tsx}` (lista: markup de `MeetingsPage`; editor: cartões de `components/ui/Card`)
- Modificar: `app/navigation.ts` (tira `sprint`), `app/router.tsx` (`/cadencias`, `/cadencias/:id`)

- [ ] **Passo 1: testes que falham:** o editor mostra "Dia 1", "Dia 3" a partir de `wait_minutes` acumulado; "Mover para cima" troca a ordem enviada no `PATCH`; cadência `locked` desabilita a edição de passos e mostra "Duplicar"; variável desconhecida devolvida pela API aparece no campo.
- [ ] **Passos 2–4** como na Tarefa 9. **Passo 5: commit** `Sprint 4: telas de cadências`.

### Task 11: Telas de campanhas, lote na lista de leads e ficha do lead

**Arquivos:**
- Criar: `frontend/src/features/campaigns/{api.ts,labels.ts,CampaignsPage.tsx,CampaignDetailPage.tsx,AddToCampaignDialog.tsx,LeadCadenceCard.tsx,LeadConversationsCard.tsx,LogCallDialog.tsx,*.test.tsx}`
- Modificar: lista de leads (ação em lote "Adicionar à campanha" ao lado de "Distribuir", mesmo padrão de seleção), ficha do lead (cartões de cadência e conversas, botão "Registrar ligação"), tarefas de ligação no dashboard ("Tarefas vencendo" ganha o número clicável e "Registrar ligação"), `navigation.ts`, `router.tsx`

- [ ] **Passo 1: testes que falham:** a prévia mostra "38 entram" e os ignorados agrupados por motivo, recolhidos; a página da campanha mostra taxa de resposta e filtra inscrições por situação; o cartão do lead mostra o próximo passo e permite encerrar; registrar ligação com "Pediu para não ligar" avisa que o telefone será bloqueado.
- [ ] **Passos 2–4** como na Tarefa 9. **Passo 5: commit** `Sprint 4: telas de campanhas e cadência na ficha do lead`.

### Task 12: Caixa de entrada e descadastro público

**Arquivos:**
- Criar: `frontend/src/features/inbox/{api.ts,InboxPage.tsx,ConversationThread.tsx,ReplyBox.tsx,InboxPage.test.tsx}`, `frontend/src/features/public/UnsubscribePage.tsx` (+ teste; layout das telas de `features/auth`)
- Modificar: `navigation.ts` (badge de não lidas por `me.inbox_unread`), `router.tsx` (`/caixa-de-entrada`, `/caixa-de-entrada/:id`, pública `/descadastro/:token` fora dos guardas)

- [ ] **Passo 1: testes que falham:** a lista destaca não lidas; WhatsApp fora da janela troca a caixa de texto pelo seletor de modelo; sandbox mostra "Simular resposta"; a página de descadastro só chama o `POST` depois do clique e mostra o endereço mascarado.
- [ ] **Passos 2–4** como na Tarefa 9. **Passo 5: commit** `Sprint 4: caixa de entrada e página de descadastro`.

### Task 13: Seeds, E2E e documentação

**Arquivos:**
- Modificar: `backend/db/seeds.rb` (conta sandbox de e-mail e WhatsApp, 2 cadências, 2 campanhas com ~80 inscrições em situações variadas, conversas e supressões), `frontend/e2e/communications.spec.ts` (fluxo do spec §Testes; lê o link de descadastro pela API do Mailpit `GET http://localhost:8026/api/v1/messages`), `docker-compose.yml` (sidekiq já roda; nada a mudar além de reconstruir a imagem), `README.md`, `docs/{ROADMAP,BUSINESS_RULES,DATABASE,API,DECISIONS,SECURITY,ARCHITECTURE}.md`
- [ ] **Passo 1:** E2E falhando → **Passo 2:** ajustes até passar com a stack do worktree (`COMPOSE_PROJECT_NAME=salesflow_s4` e portas alternativas por variável, se a stack da pasta principal estiver de pé).
- [ ] **Passo 3:** suíte completa: `bundle exec rspec && bundle exec rubocop && bundle exec brakeman -q`; `npm run lint && npm run typecheck && npm test`; OpenAPI regenerada sem diferença.
- [ ] **Passo 4: commit** `Sprint 4: E2E, seeds e documentação`.
