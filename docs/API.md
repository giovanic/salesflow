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

| HTTP | `code` | Quando |
|---|---|---|
| 202 | — | Importação iniciada, exportação pedida (o corpo traz o registro) |
| 409 | `conflict` | Importação já iniciada |
| 410 | `gone` | Download de exportação expirada |

**Especificação OpenAPI:** `GET /api/v1/openapi.yaml` (sem autenticação). É gerada dos request specs: `docker compose exec backend sh -c 'OPENAPI=1 RAILS_ENV=test bundle exec rspec spec/requests'` reescreve `backend/doc/openapi.yaml`.

## Endpoints (Sprint 1)

| Método e caminho | Autenticação | Permissão | Descrição |
|---|---|---|---|
| `POST /auth/sign_up` | — | — | `{name, email, password}` → cria conta e sessão (60/h por IP) |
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
| `GET /organization/logo` | sim | membro | Imagem PNG do logo; 404 sem logo |
| `POST /organization/logo` | sim | `organization.manage` | Multipart `file`: PNG de até 200 KB e 640 × 320 px → organização com o novo `logo_version` |
| `DELETE /organization/logo` | sim | `organization.manage` | Remove o logo |
| `GET /memberships` | sim | `members.read` | Paginado; `?status=active\|suspended` |
| `PATCH /memberships/:id` | sim | `members.manage` | `{role_id?, status?}` |
| `DELETE /memberships/:id` | sim | `members.manage` | Remove o acesso |
| `GET /invitations` | sim | `members.read` | Convites pendentes |
| `POST /invitations` | sim | `members.manage` | `{email, role_id}` |
| `POST /invitations/:id/resend` | sim | `members.manage` | Novo link (invalida o anterior) |
| `DELETE /invitations/:id` | sim | `members.manage` | Revoga |
| `GET /invitation_tokens/:token` | — | — | Dados públicos do convite (300/10 min por IP) |
| `POST /invitation_tokens/:token/accept` | sim (e-mail convidado) | — | Aceita e ativa a organização |
| `GET /roles` | sim | `members.read` | Funções com contagem de membros |
| `POST /roles` · `PATCH /roles/:id` · `DELETE /roles/:id` | sim | `roles.manage` | Funções personalizadas e permissões |
| `GET /permissions` | sim | — | Catálogo agrupado |
| `GET /audit_logs` | sim | `audit_logs.read` | Paginado; `?action_name=` |

Fora do prefixo: `GET /up` e `GET /health/ready`.

## Endpoints (Sprint 2 — CRM)

| Método e caminho | Permissão | Descrição |
|---|---|---|
| `GET /companies` · `GET /companies/:id` | `companies.read` | Filtros `q`, `tag_id`, `segment`, `state`, `sort=name\|recent` |
| `POST /companies` · `PATCH /companies/:id` · `DELETE /companies/:id` | `companies.manage` | `tags[]` (nomes) cria as tags que não existirem. Não exclui empresa com leads |
| `GET /contacts` · `GET /contacts/:id` | `contacts.read` | Filtros `q`, `tag_id`, `company_id`, `legal_basis`, `sort` |
| `POST /contacts` · `PATCH /contacts/:id` · `DELETE /contacts/:id` | `contacts.manage` | `legal_basis` obrigatório. Não exclui contato com leads |
| `GET /leads` · `GET /leads/:id` | `leads.read` (próprios) ou `leads.read_all` | Filtros `q`, `tag_id`, `pipeline_stage_id`, `owner_id=me\|none\|<id>`, `status=open\|won\|lost`, `company_id`, `contact_id`, `source`, `sort` |
| `POST /leads` · `PATCH /leads/:id` · `DELETE /leads/:id` | `leads.manage` (+ `leads.assign` para definir/trocar `owner_id`) | Aceita `contact`/`company` aninhados para criar junto; `lost_reason` obrigatório em etapa de descarte |
| `GET /{companies,contacts,leads}/:id/history` | leitura do registro | Histórico paginado |
| `GET /activities` | leitura do alvo | `?lead_id=` · `contact_id` · `company_id` |
| `POST /activities` | edição do alvo | `{kind, subject, body, outcome, due_at, completed, lead_id\|contact_id\|company_id}` |
| `PATCH /activities/:id` · `DELETE /activities/:id` | autor | Concluir tarefa: `{completed: true}` |
| `GET /pipeline_stages` | `leads.read` ou `leads.read_all` | Com `leads_count` |
| `POST` · `PATCH /pipeline_stages/:id` · `PUT /pipeline_stages/reorder` | `crm.configure` | `reorder`: `{ids: [...]}` na ordem nova |
| `DELETE /pipeline_stages/:id` | `crm.configure` | `?move_to_id=` obrigatório se a etapa tiver leads; não exclui a última etapa em andamento |
| `GET /tags` | leitura de qualquer módulo do CRM | Com `usage_count` |
| `POST` · `PATCH` · `DELETE /tags/:id` | `crm.configure` | |
| `POST /data_imports` | `leads.import` + `manage` de cada tabela gravada (leads: leads, contatos e empresas) | Multipart `{kind, file}`, cabeçalho `Idempotency-Key` opcional; até 10 MB, 30/h por usuário. Resposta traz colunas e mapeamento sugerido |
| `PATCH /data_imports/:id` | idem | `{mapping[], options{duplicate_strategy: skip\|update, legal_basis, source, pipeline_stage_id, owner_id, tags[]}}` → devolve a pré-visualização das 20 primeiras linhas |
| `POST /data_imports/:id/start` | idem | 202; 409 se já iniciada; até 50 mil linhas |
| `GET /data_imports` · `GET /data_imports/:id` | `leads.import` | Progresso, contadores e erros por linha |
| `POST /data_exports` | `data.export` + leitura do recurso | `{resource, filters}` (os da listagem); 202; 30/h por usuário |
| `GET /data_exports` · `GET /data_exports/:id` | `data.export` | Só as exportações do próprio usuário |
| `GET /data_exports/:id/download` | quem pediu | CSV (UTF-8 com BOM, `;`); 410 após 24 h |

## Endpoints (Sprint 3 — Operação SDR)

| Método e caminho | Permissão | Descrição |
|---|---|---|
| `GET /teams` · `GET /teams/:id` | `teams.read` | Equipes com membros (`receives_leads`, situação), gestor, `auto_assign` e `default` |
| `POST /teams` · `PATCH /teams/:id` · `DELETE /teams/:id` | `teams.manage` | `{name, description, manager_id, auto_assign, default, members: [{user_id, receives_leads}]}`; `members` substitui a lista |
| `POST /leads/assignments` | `leads.assign` | `{lead_ids[] (até 500), owner_id \| team_id}` → `{assigned, by_owner: [{user_id, name, count}]}` (`assigned` conta só as trocas de fato); 422 se a equipe não tem ninguém recebendo leads |
| `POST /leads` | (como antes) | `auto_assign: true` distribui pela equipe padrão; `meta.auto_assign` = `assigned` \| `no_eligible_member` |
| `PATCH /data_imports/:id` | (como antes) | `options.auto_assign: true` (sem `owner_id`) distribui as linhas sem responsável |
| `GET /activities?mine=true` | `leads.read` ou `leads.read_all` | Tarefas abertas de quem pede, da que vence antes para a que vence depois |
| `GET /meetings` · `GET /meetings/:id` | `meetings.read` | Filtros `from`, `to` (datas no fuso da organização), `status`, `booked_by_id`, `assigned_to_id`, `lead_id`, `upcoming=1` (agendadas desde o início de hoje, em ordem crescente). Cada reunião traz `can_edit` |
| `POST /meetings` · `PATCH /meetings/:id` | `meetings.manage` | `{lead_id, assigned_to_id, scheduled_at, duration_minutes, location, notes}`; editar só reunião agendada |
| `POST /meetings/:id/status` | `meetings.manage` | `{status: held\|no_show\|canceled, outcome?, canceled_reason?}` |
| `GET /goals` | `teams.read` ou `analytics.read` | `?period=week\|month&starts_on=` (padrão: mês atual); cada meta com `progress` e `percent` |
| `POST /goals` · `PATCH /goals/:id` · `DELETE /goals/:id` | `teams.manage` | `{metric, period, starts_on, target, user_id \| team_id}`; editar muda só `target` |
| `POST /goals/copy_previous` | `teams.manage` | `{period, starts_on}` → `{copied}` |
| `GET /analytics/metrics` | `analytics.read` ou `teams.read` | Catálogo de indicadores `[{key, label}]` |
| `GET /analytics/summary` | `analytics.read` | `?from=&to=&team_id=&user_id=` → totais, funil, convertidos, descartados, motivos, reuniões por situação e comparecimento; `meta.ignored_filters` |
| `GET /analytics/productivity` | `analytics.read` | Mesmos filtros → uma linha por pessoa com indicadores, carteira e metas do período |

`GET /leads/:id` passa a trazer `can_edit` (falso para o executivo que vê o lead só pela reunião).

## Endpoints (Sprint 4 — Comunicações)

| Método e caminho | Permissão | Descrição |
|---|---|---|
| `GET /channel_accounts` · `GET /channel_accounts/:id` | `integrations.manage` | Contas com `settings` e `has_credentials` (nunca as credenciais); WhatsApp Cloud traz `webhook_url` e `verify_token` |
| `POST /channel_accounts` · `PATCH` · `DELETE /channel_accounts/:id` | `integrations.manage` | `{channel, provider, name, user_id, default, daily_limit, settings{…}, credentials{…}}`; credencial em branco mantém a atual |
| `POST /channel_accounts/:id/test` · `POST /channel_accounts/:id/sync_templates` | `integrations.manage` | Testa a conexão (situação vai para a conta) · sincroniza os modelos do WhatsApp |
| `GET /whatsapp_templates` | `campaigns.manage` ou `inbox.reply` | Modelos aprovados da conta padrão de WhatsApp |
| `PUT /contacts/:contact_id/consents/:channel` | edição do contato | `{status: opted_in\|opted_out, source}` |
| `GET /suppressions` · `POST /suppressions` · `DELETE /suppressions/:id?reason=` | `privacy.manage` | Busca por endereço; incluir com nota; remover exige motivo; auditado |
| `GET /cadences` · `GET /cadences/:id` | `campaigns.read` | Com passos, `campaigns_count` e `locked` (em uso por campanha iniciada) |
| `POST /cadences` · `PATCH` · `DELETE /cadences/:id` | `campaigns.manage` | `{name, description, status, send_days[], send_start_minute, send_end_minute, stop_on_meeting, steps: [{kind, wait_minutes, subject, body, template_name, template_language, template_params[], reply_in_thread}]}`; `steps` substitui a lista (bloqueado se `locked`) |
| `POST /cadences/:id/duplicate` · `POST /cadences/:id/preview` | `campaigns.manage` · `campaigns.read` | Cópia em rascunho · `{lead_id}` → passos com as variáveis preenchidas e o dia de cada um |
| `GET /campaigns` · `GET /campaigns/:id` · `GET /campaigns/:id/stats` | `campaigns.read` | Lista com `summary` (inscritos, ativos, contatados, responderam, taxa) · resultados completos |
| `POST /campaigns` · `PATCH /campaigns/:id` | `campaigns.manage` | `{name, description, cadence_id}` (cadência só muda em rascunho) |
| `POST /campaigns/:id/status` | `campaigns.manage` | `{status: running\|paused\|finished}` (iniciar exige cadência ativa) |
| `POST /campaigns/:id/preview_leads` · `POST /campaigns/:id/add_leads` | `campaigns.manage` + ver os leads | `{lead_ids[] (até 500)}` → `{added, skipped: {motivo: [ids]}}`; a prévia não grava |
| `GET /cadence_enrollments` | `campaigns.read` ou ver o lead | `?campaign_id=&lead_id=&status=`; com `next_step` e `can_change` |
| `POST /cadence_enrollments/:id/status` | `campaigns.manage` ou editar o lead | `{status: paused\|active\|stopped}` |
| `GET /conversations` · `GET /conversations/:id` | `inbox.read` + ver o lead | Filtros `scope=mine`, `contact_id`, `channel`, `status`, `unread=1`; lista com `preview`; abrir traz `messages` e zera as não lidas |
| `POST /conversations/:id/reply` | `inbox.reply` + editar o lead | `{body}` ou `{template_name, template_language, template_params[]}`; 422 `outside_window` para texto livre no WhatsApp após 24 h |
| `POST /conversations/:id/status` | `inbox.reply` | `{status: open\|closed}` |
| `POST /conversations/:id/simulate` | como responder; só conta sandbox (senão 404) | `{event: reply\|delivered\|failed, body?}` |
| `POST /leads/:lead_id/calls` | editar o lead | `{outcome: answered\|no_answer\|voicemail\|wrong_number\|do_not_call, notes, task_id?}` → atividade `call`; conclui a tarefa do passo |
| `GET /activities` | (como antes) | Tarefas de passo de ligação trazem `cadence_step_run_id` e `call_phone` |
| `GET /me` | (como antes) | `inbox_unread`: soma das não lidas das conversas abertas visíveis |

**Rotas públicas (sem sessão, com limite de requisições):**

| Método e caminho | Descrição |
|---|---|
| `GET /api/v1/unsubscribe/:token` | Para quem é o link: organização, canal, endereço mascarado e se já está descadastrado |
| `POST /api/v1/unsubscribe/:token` | Descadastra (também o POST de um clique do `List-Unsubscribe-Post`, RFC 8058). Idempotente |
| `GET /webhooks/whatsapp/:token` | Verificação da Meta (`hub.mode`, `hub.verify_token`, `hub.challenge`) |
| `POST /webhooks/whatsapp/:token` | Eventos do WhatsApp; exige `X-Hub-Signature-256` válido (401 sem gravar nada); responde 200 e processa em segundo plano; evento repetido é ignorado |

## Endpoints (Sprint 5 — AI Copilot)

| Método e caminho | Permissão | Descrição |
|---|---|---|
| `GET /ai_settings` · `PATCH /ai_settings` | `ai.use` ou `organization.manage` · `organization.manage` | `{enabled, accept_terms, monthly_credit_limit, user_daily_limit}`; ligar sem `accept_terms` → 422 `terms_required`; limite fora de 1…teto → 422 `validation_failed`; auditado |
| `POST /ai_requests` | `ai.use` + o acesso do recurso | `{feature, lead_id\|conversation_id\|meeting_id\|cadence_id, params{tom, instrucao, posicao, from, to, team_id}, force}` → 202 com o pedido `pending` (ou 200 com um resultado igual das últimas 24 h, `reused: true`, sem custo). 422 `ai_disabled`, `ai_limit_reached` (`details: {limit: monthly\|daily, resets_at}`), `whatsapp_window_closed`, `validation_failed`; registro fora do alcance → 404 |
| `GET /ai_requests/:id` | dono do pedido | Situação, `result`, `error_code`, `credits`, `reused`, `feedback`, `applied_at`; a tela consulta enquanto `pending`/`running` |
| `GET /ai_requests` | `ai.use` | Os pedidos da pessoa, `?feature=&lead_id=&…&page=&per_page=`; `latest=1` devolve o último em aberto ou pronto de cada recurso (sem paginação) |
| `POST /ai_requests/:id/feedback` · `POST /ai_requests/:id/applied` | dono do pedido | `{rating: useful\|not_useful, comment?}` · `{applied_action}`: só registram; não mudam o CRM |
| `GET /ai_usage` | `ai.use` ou `organization.manage` | `?month=AAAA-MM` → créditos usados, reservados e limite; por recurso (pedidos, créditos, taxa de útil e de uso) e por pessoa; `me` com os pedidos de hoje e o limite diário. Sem `organization.manage`/`analytics.read_team`, só o próprio consumo (limite e reservas nulos) |
| `GET /me` | (como antes) | `current_organization.ai_enabled` |

Recursos e acessos: `lead_summary`, `next_action`, `qualification` (ver o lead) · `conversation_analysis` (ver a conversa) · `reply_draft` (responder a conversa; WhatsApp só dentro da janela de 24 h) · `cadence_step_draft` (editar a cadência) · `meeting_prep` (ver a reunião) · `team_insights` (`ai.insights` + `analytics.read_team`; `from`/`to`/`team_id`).

## Endpoints (Sprint 7 — Privacidade e plano)

Privacidade exige `privacy.manage`; plano, `billing.manage`.

| Método e caminho | Descrição |
|---|---|
| `GET /privacy_requests` | `?status=pending\|open\|in_progress\|completed\|rejected&kind=&overdue=1&page=`; ordenadas pelo prazo |
| `POST /privacy_requests` · `GET /privacy_requests/:id` · `PATCH /privacy_requests/:id` | `{kind, subject_name, subject_email, subject_phone, received_at, received_via, notes}`; editar só `notes` e `response` |
| `POST /privacy_requests/:id/verify_identity` | Marca a identidade como conferida. Sem isso, as ações respondem 422 `identity_required` |
| `GET /privacy_requests/:id/matches` · `PUT /privacy_requests/:id/contacts` | Contatos que batem com o e-mail ou telefone · `{contact_ids}` marca quais são o titular |
| `POST /privacy_requests/:id/report` · `GET /privacy_requests/:id/report_download?file=html\|json` | 202 e gera em segundo plano; a solicitação traz `report_available`. Vencido → 410 |
| `POST /privacy_requests/:id/anonymize` | `{confirmation: "nome do contato"}`; irreversível. Nome diferente → 422 `confirmation_mismatch` |
| `POST /privacy_requests/:id/suppress` | Bloqueia todos os canais do titular (oposição) |
| `POST /privacy_requests/:id/complete` · `POST /privacy_requests/:id/reject` | `{response}` · `{rejection_reason}`. Encerrada não muda mais: 422 `request_closed` |
| `GET /privacy_incidents` · `POST` · `GET /:id` · `PATCH /:id` | `{title, description, detected_at, occurred_at, data_categories, affected_subjects, risk_level, containment, status, anpd_notified_at, subjects_notified_at}`; devolve `notification_due_on` |
| `GET /retention_settings` · `PUT /retention_settings` | Prazos, os fixos e a prévia do que a próxima limpeza atinge; passar valores no GET mostra a prévia sem salvar. Ligar a anonimização de contatos parados, ou encurtar o prazo dela, sem `accept: true` → 422 `confirmation_required` |
| `GET /plan` | `{current, usage, plans}`; limite nulo = sem limite; preço em reais por mês, nulo = sob consulta |

No limite do plano, a criação responde 422 `plan_limit_reached` com `details: {limit, max}` (`members`, `leads`, `campaigns` ou `integrations`). Outros códigos da privacidade: `contacts_required`, `invalid_contacts`, `invalid_kind`, `erasure_locked`.

Fora de `/api/v1`: `GET /health/metrics`, com `Authorization: Bearer METRICS_TOKEN` (ver [OPERATIONS.md](OPERATIONS.md)).

## Pendente

- `Idempotency-Key` enviado pelo cliente nas respostas da caixa de entrada (hoje cada POST é uma mensagem nova; a tela bloqueia o duplo clique).
- Limite de requisições por organização: hoje é por IP ou por pessoa.
