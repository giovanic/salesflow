# Sprint 3 — Operação SDR: plano de implementação

> **Para agentes:** SUB-SKILL OBRIGATÓRIA: use superpowers:subagent-driven-development (recomendado) ou superpowers:executing-plans para executar este plano tarefa a tarefa. Os passos usam caixas (`- [ ]`) para acompanhamento.

**Objetivo:** equipes, distribuição manual e automática de leads, reuniões, metas e indicadores com dashboard filtrável sobre o CRM da Sprint 2.

**Arquitetura:** monólito Rails (ADR-001). Domínios novos em `app/services/{teams,distribution,meetings,goals,analytics}`, modelos no namespace raiz, policies Pundit e serializers PORO no padrão existente. Indicadores calculados ao vivo por consultas SQL agrupadas (sem tabela de totais). SPA React com React Query, um diretório por feature em `frontend/src/features`.

**Stack:** Rails 8.1, PostgreSQL 16, acts_as_tenant, Pundit, RSpec + rspec-openapi; React 19, TanStack Query, Vitest, Playwright.

**Spec:** [docs/superpowers/specs/2026-12-04-sprint-3-sdr-operations-design.md](../specs/2026-12-04-sprint-3-sdr-operations-design.md). Leia o spec antes de cada tarefa; este plano não repete as regras que estão lá.

## Restrições globais

- Toda tabela nova: `id: :uuid`, `organization_id NOT NULL` com FK `on_delete: :cascade`, índice único `(organization_id, id)`, índices começando por `organization_id`, **FK composta** `(organization_id, x_id) → x(organization_id, id)` para cada referência a tabela da organização (modelo: `db/migrate/20261204170500_create_leads.rb`). Migrations reversíveis.
- Modelos com `acts_as_tenant :organization`. Referências a usuários: FK simples para `users` (`on_delete: :nullify` ou `:cascade`, como em `leads`) **e** validação de membro ativo quando o spec pede.
- Nenhuma permissão nova no catálogo. Use: `teams.read`, `teams.manage`, `leads.assign`, `leads.read`, `leads.read_all`, `leads.manage`, `meetings.read`, `meetings.manage`, `analytics.read`, `analytics.read_team`.
- Serviços: `ApplicationService` (`Classe.call(...)`); erros por `ApplicationError` e subclasses (`Forbidden`, `Conflict`, `BusinessRule`). Erros de validação com `code: "validation_failed"`.
- Toda resposta segue `docs/API.md` (`render_data`, `paginate`). Registro de outra organização → 404.
- Request specs geram a OpenAPI: caminhos felizes sem marca; negativos/isolamento com `openapi: false`. Rodar `OPENAPI=1 bundle exec rspec spec/requests` e commitar `backend/doc/openapi.yaml` ao fim de cada tarefa de backend que mude a API.
- Frontend: só `src/components/ui` + Tailwind, sem bibliotecas novas (ADR-009). Copie o markup da tela vizinha indicada em cada tarefa. Textos em pt-BR.
- Datas de período sempre no fuso `organizations.timezone`.
- Comandos: backend `cd backend && bundle exec rspec <arquivo>`; frontend `cd frontend && npx vitest run <arquivo>`. Antes de cada commit: `bundle exec rubocop` (backend) ou `npm run lint && npm run typecheck` (frontend).
- Mensagens de commit em português, terminando com `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Foco da revisão

1. **Membro suspenso ou removido** depois de entrar numa equipe: o rodízio o pula; removido some da equipe; o relatório não quebra com histórico de alguém que saiu (nome vem de `users`, não de `memberships`). Testes: Tarefa 2 (rodízio) e Tarefa 1 (remoção).
2. **Equipe sem ninguém elegível** (todos suspensos ou com `receives_leads = false`) com distribuição ligada: o lead é criado sem responsável e a resposta traz `meta.auto_assign: "no_eligible_member"`; a importação não falha a linha. Teste na Tarefa 2.
3. **Borda de período no fuso**: atividade às 23h30 de 30/11 em São Paulo (02h30 UTC de 01/12) conta em novembro, não em dezembro. Teste na Tarefa 7.
4. **Usuário sem `analytics.read_team` mandando `team_id`/`user_id` de outra pessoa** na URL: o servidor ignora e devolve só os números dele (não 403, para a tela não quebrar). Teste na Tarefa 7.
5. **Reunião reatribuída ou lead trocado de dono**: o executivo antigo perde o acesso ao lead; o novo ganha. Teste na Tarefa 5.

---

### Tarefa 1: Equipes (backend)

**Arquivos:**
- Criar: `backend/db/migrate/20261205090000_create_teams.rb` (tabelas `teams`, `team_memberships`, coluna `organizations.default_team_id`)
- Criar: `backend/app/models/team.rb`, `backend/app/models/team_membership.rb`
- Modificar: `backend/app/models/organization.rb` (`belongs_to :default_team, class_name: "Team", optional: true`)
- Criar: `backend/app/policies/team_policy.rb`
- Criar: `backend/app/services/teams/save.rb`, `backend/app/services/teams/destroy.rb`
- Criar: `backend/app/serializers/team_serializer.rb`
- Criar: `backend/app/controllers/api/v1/teams_controller.rb`; rota `resources :teams, only: %i[index show create update destroy]`
- Modificar: `backend/app/services/members/remove.rb` (apaga a `TeamMembership` do usuário na mesma transação)
- Modificar: `backend/app/serializers/organization_serializer.rb` (campo `auto_assign_available`)
- Testes: `backend/spec/models/team_spec.rb`, `backend/spec/requests/api/v1/teams_spec.rb`, `backend/spec/factories/teams.rb`

**Interfaces:**
- Produz: `Team` (`name`, `description`, `manager_id`, `auto_assign`, `last_assigned_user_id`; `has_many :team_memberships`; `has_many :members, through: :team_memberships, source: :user`); `TeamMembership` (`team_id`, `user_id`, `receives_leads`); `Organization#default_team`; `Organization#auto_assign_available?` → `default_team&.auto_assign == true`.
- Produz: `Teams::Save.call(team:, attributes:) → Team`. Atributos: `name`, `description`, `manager_id`, `auto_assign`, `default` (bool, liga/desliga `organizations.default_team_id`), `members: [{ user_id:, receives_leads: }]` (substitui a lista inteira quando presente).
- Produz: `Teams::Destroy.call(team:)`.
- Produz: JSON `{ id, name, description, manager: {id,name}|null, auto_assign, default, members: [{ user_id, name, receives_leads, status }], created_at, updated_at }`.

Migration: `team_memberships` com índice único `(organization_id, user_id)` (uma equipe por pessoa) e FK composta para `teams` com `on_delete: :cascade`; `teams` com índice único `(organization_id, lower(name))`; `organizations.default_team_id` com FK `on_delete: :nullify`; `teams.last_assigned_user_id` sem FK (é só ponteiro).

- [ ] **Passo 1: testes de modelo que falham** em `spec/models/team_spec.rb`:
  - `"não aceita a mesma pessoa em duas equipes"` → segunda `TeamMembership` do mesmo usuário é inválida com erro em `user_id`.
  - `"só aceita membro ativo da organização"` → usuário suspenso ou de outra organização → inválido.
  - `"nome único sem diferenciar maiúsculas"` → `"SDR Sul"` e `"sdr sul"` → segundo inválido.
- [ ] **Passo 2:** `bundle exec rspec spec/models/team_spec.rb` → FAIL (`uninitialized constant Team`).
- [ ] **Passo 3:** migration + modelos. `bin/rails db:migrate` e `bin/rails db:rollback && bin/rails db:migrate` (schema idêntico).
- [ ] **Passo 4:** rodar o spec → PASS.
- [ ] **Passo 5: request specs que falham** em `spec/requests/api/v1/teams_spec.rb` (organização com gestor `sales_manager`, dois `sdr`, um `viewer`):
  - gestor cria `{ name: "SDR Sul", auto_assign: true, default: true, members: [{ user_id: sdr1, receives_leads: true }, { user_id: sdr2, receives_leads: false }] }` → 201; `data["default"] == true`; `GET /api/v1/organization` → `auto_assign_available == true`; `AuditLog` com `action: "team.created"`.
  - gestor move `sdr1` para outra equipe via `members` da segunda → 422 `validation_failed` (já está em outra equipe).
  - excluir a equipe padrão → 204; `organization.default_team_id` nulo; `auto_assign_available == false`; metas da equipe apagadas (a partir da Tarefa 6 — deixar o FK em `goals` com cascade).
  - `viewer` lista (200) mas não cria (403); `sdr` sem `teams.manage` → 403 no `PATCH` (`openapi: false`).
  - isolamento: `GET /api/v1/teams/<id de outra org>` → 404 (`openapi: false`).
  - remover membro da organização (`DELETE /api/v1/memberships/:id`) tira a pessoa da equipe.
- [ ] **Passo 6:** rodar → FAIL. **Passo 7:** policy, serviços, serializer, controller, rota, alteração em `Members::Remove`. Auditoria: `team.created`, `team.updated` (changeset com campos e lista de membros antes/depois), `team.destroyed`.
- [ ] **Passo 8:** `bundle exec rspec spec/requests/api/v1/teams_spec.rb spec/models/team_spec.rb spec/requests/api/v1/memberships_spec.rb` → PASS; `OPENAPI=1 bundle exec rspec spec/requests`; `bundle exec rubocop`.
- [ ] **Passo 9: commit** `Sprint 3: equipes (modelo, API e auditoria)`.

### Tarefa 2: Rodízio e distribuição automática (cadastro e importação)

**Arquivos:**
- Criar: `backend/app/services/distribution/round_robin.rb`
- Modificar: `backend/app/models/concerns/tracks_history.rb` (`record_history!(action, changeset = {}, metadata: {})`, mesclado ao `import_id`; e `after_create { record_history!("created", {}, metadata: history_metadata_for("created")) }` com `history_metadata_for` padrão `{}`)
- Modificar: `backend/app/models/lead.rb` (metadados do histórico; `attr_accessor :assignment_via`)
- Modificar: `backend/app/services/crm/save_lead.rb` (atributo `auto_assign`)
- Modificar: `backend/app/controllers/api/v1/leads_controller.rb` (permitir `:auto_assign`; devolver `meta: { auto_assign: ... }` no create)
- Modificar: `backend/app/services/imports/configure.rb` (opção `auto_assign`), `backend/app/services/imports/row_importer.rb` (`owner_for`)
- Testes: `backend/spec/services/distribution/round_robin_spec.rb`, acréscimos em `spec/requests/api/v1/leads_spec.rb` e `spec/requests/api/v1/data_imports_spec.rb`

**Interfaces:**
- Consome: `Team`, `TeamMembership`, `Organization#default_team` (Tarefa 1).
- Produz: `Distribution::RoundRobin.next_owner(team) → String|nil` (user_id; precisa rodar dentro de transação; trava a linha da equipe e atualiza `last_assigned_user_id`). `Distribution::RoundRobin.eligible_user_ids(team) → Array<String>` (ordenados por `user_id`).
- Produz: metadados de histórico do lead, usados pelos indicadores (Tarefa 7): evento `created` → `{"owner_id" => owner_id}` (mais `"via" => "auto_assign"` quando distribuído); `owner_changed` → `{"owner_id" => novo owner_id, "via" => "manual"|"auto_assign"|"bulk_assign"}`; `stage_changed` → `{"to_kind" => "open"|"won"|"lost", "owner_id" => owner_id}`. Ausência de dono → chave `owner_id` com `nil`.

Algoritmo do rodízio (dentro da transação do chamador):

```ruby
team.lock!                                    # SELECT … FOR UPDATE
ids = eligible_user_ids(team)                 # receives_leads AND membership ativa, ORDER BY user_id
return nil if ids.empty?
nxt = ids.find { _1 > team.last_assigned_user_id.to_s } || ids.first
team.update_columns(last_assigned_user_id: nxt)
nxt
```

- [ ] **Passo 1: testes que falham** em `round_robin_spec.rb`:
  - `"reparte em ordem e volta ao início"`: 3 elegíveis, 7 chamadas → cada um recebe 2 ou 3 e a sequência é cíclica.
  - `"pula suspensos e quem não recebe leads"`.
  - `"devolve nil sem elegíveis"`.
  - `"não repete a pessoa sob concorrência"` (`self.use_transactional_tests = false`, limpando os dados no `after`): 2 elegíveis, 2 threads com `ActiveRecord::Base.connection_pool.with_connection` e `Lead.transaction { next_owner(team) }` → resultados diferentes.
- [ ] **Passo 2:** rodar → FAIL. **Passo 3:** implementar. **Passo 4:** rodar → PASS.
- [ ] **Passo 5: testes de request que falham:**
  - `leads_spec`: gestor (`leads.assign`) cria com `auto_assign: true` e equipe padrão ligada → `data["owner"]["id"]` é o primeiro elegível; o evento `created` do histórico tem `metadata.owner_id` = esse elegível e `metadata.via == "auto_assign"` (não há `owner_changed` na criação).
  - `leads_spec`: SDR sem `leads.assign` com `auto_assign: true` → 403 `missing_permissions: ["leads.assign"]` (`openapi: false`).
  - `leads_spec`: `auto_assign: true` sem equipe padrão ou sem elegíveis → 201, `owner` nulo, `json["meta"]["auto_assign"] == "no_eligible_member"`.
  - `leads_spec`: mudar a etapa para `won` grava `stage_changed` com `metadata` `{"to_kind"=>"won","owner_id"=>...}`.
  - `data_imports_spec`: importação de 4 linhas sem coluna de responsável, opção `auto_assign: true`, 2 elegíveis → 2 leads para cada; opção recusada (403) para quem não tem `leads.assign`; `auto_assign` e `owner_id` juntos → 422.
- [ ] **Passo 6:** rodar → FAIL. **Passo 7:** implementar. Em `SaveLead#assign_owner`, quando `@attributes[:auto_assign]` for verdadeiro num lead novo: exige `leads.assign`, ignora `owner_id`, `owner_id = RoundRobin.next_owner(Current.organization.default_team)` se `auto_assign_available?`, e `assignment_via = "auto_assign"`. O serviço expõe `#auto_assign_result` (`"assigned"`, `"no_eligible_member"` ou `nil`) para o controller. Em `RowImporter#owner_for`, com `@import.option(:auto_assign)` e e-mail vazio: usar o rodízio (o `Lead.new` já roda na transação da linha).
- [ ] **Passo 8:** `bundle exec rspec spec/services/distribution spec/requests/api/v1/leads_spec.rb spec/requests/api/v1/data_imports_spec.rb` → PASS; suíte inteira → PASS (a mudança em `TracksHistory` toca empresa e contato); OpenAPI; rubocop.
- [ ] **Passo 9: commit** `Sprint 3: distribuição automática por rodízio`.

### Tarefa 3: Distribuição em lote

**Arquivos:**
- Criar: `backend/app/services/distribution/bulk_assign.rb`
- Modificar: `backend/app/controllers/api/v1/leads_controller.rb` (ação `assign`), rota `post "leads/assignments", to: "leads#assign"` **antes** de `resources :leads`
- Modificar: `backend/app/policies/lead_policy.rb` (`assign? = can?("leads.assign")`)
- Teste: `backend/spec/requests/api/v1/lead_assignments_spec.rb`

**Interfaces:**
- Consome: `Distribution::RoundRobin.eligible_user_ids` (Tarefa 2).
- Produz: `POST /api/v1/leads/assignments` com `{ lead_ids: [...], owner_id: }` **ou** `{ lead_ids: [...], team_id: }` → 200 `{ data: { assigned: N, by_owner: [{ user_id, name, count }] } }`.
- Produz: `Distribution::BulkAssign.call(lead_ids:, owner_id: nil, team_id: nil) → { assigned:, by_owner: }`.

Com `team_id`, os leads são repartidos em sequência a partir do ponteiro da equipe (mesma ordem do rodízio, uma trava só para o lote), e o ponteiro avança até o último usado. Leads buscados por `policy_scope(Lead)`; id fora do escopo → 404 do lote inteiro. Mais de 500 ids → 422. Cada lead gera `owner_changed` com `via: "bulk_assign"` (lead que já é da pessoa não gera evento nem conta). Um `AuditLog` `leads.bulk_assigned` com `metadata: { count:, owner_id:|team_id: }`.

- [ ] **Passo 1: testes que falham:** gestor reparte 5 leads entre equipe de 2 → `by_owner` com contagens 3 e 2; atribuir 3 leads a uma pessoa → 3 eventos `owner_changed` com `via: "bulk_assign"` e 1 `AuditLog`; `owner_id` e `team_id` juntos → 422; 501 ids → 422; lead de outra organização na lista → 404 e nada muda (`openapi: false`); SDR → 403 (`openapi: false`); `owner_id` de membro suspenso → 422.
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar (uma transação para o lote). **Passo 4:** PASS + OpenAPI + rubocop.
- [ ] **Passo 5: commit** `Sprint 3: distribuição de leads em lote`.

### Tarefa 4: Metadados de etapa nos eventos antigos

**Arquivos:**
- Criar: `backend/db/migrate/20261205090100_backfill_lead_history_metadata.rb`
- Teste: `backend/spec/migrations/backfill_lead_history_metadata_spec.rb`

Migration de dados (SQL puro, `up` apenas; `down` vazio e comentado como irreversível sem perda): para eventos `stage_changed` de `Lead` sem `metadata ? 'to_kind'`, preencher `to_kind` com o `kind` da etapa cujo `name` = `changeset->'stage'->>1` na mesma organização (só quando houver exatamente uma etapa com esse nome); `owner_id` não é preenchido (desconhecido). Eventos que não casam ficam como estão e **não contam** em convertidos — limitação a documentar na Tarefa 12.

- [ ] **Passo 1: teste que falha:** cria etapa "Ganho" (`won`), evento antigo `changeset {"stage"=>["Novo","Ganho"]}` sem metadata; roda `up` → `metadata["to_kind"] == "won"`; evento com nome de etapa inexistente fica intacto.
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar. **Passo 4:** PASS; `db:rollback` e `db:migrate` funcionam.
- [ ] **Passo 5: commit** `Sprint 3: preenche o tipo da etapa no histórico antigo`.

### Tarefa 5: Reuniões (backend)

**Arquivos:**
- Criar: `backend/db/migrate/20261205090200_create_meetings.rb`
- Criar: `backend/app/models/meeting.rb`, `backend/app/policies/meeting_policy.rb`, `backend/app/serializers/meeting_serializer.rb`
- Criar: `backend/app/services/meetings/save.rb`, `backend/app/services/meetings/change_status.rb`
- Criar: `backend/app/queries/meetings_query.rb`
- Criar: `backend/app/controllers/api/v1/meetings_controller.rb`; rotas `resources :meetings, only: %i[index show create update]` com `post :status, on: :member`
- Modificar: `backend/app/policies/lead_policy.rb` (acesso de leitura do executivo)
- Modificar: `backend/app/models/lead.rb` (`has_many :meetings, dependent: :delete_all`)
- Testes: `backend/spec/models/meeting_spec.rb`, `backend/spec/requests/api/v1/meetings_spec.rb`, acréscimos em `spec/requests/api/v1/crm_tenant_isolation_spec.rb` e `spec/policies/policies_spec.rb`

**Interfaces:**
- Produz: `Meeting::STATUSES = %w[scheduled held no_show canceled]`; colunas do spec §3; FK composta para `leads` com cascade; `booked_by_id`, `assigned_to_id`, `created_by_id` → `users`.
- Produz: `Meetings::Save.call(actor:, meeting:, attributes:)` (atributos `lead_id`, `assigned_to_id`, `booked_by_id`, `scheduled_at`, `duration_minutes`, `location`, `notes`); `Meetings::ChangeStatus.call(actor:, meeting:, status:, outcome: nil, canceled_reason: nil)`.
- Produz: `MeetingsQuery` filtros `from`, `to` (datas, fuso da organização, sobre `scheduled_at`), `status`, `booked_by_id`, `assigned_to_id`, `lead_id`, `upcoming=1` (`scheduled`, `scheduled_at >= agora`, ordem crescente); padrão: `scheduled_at` decrescente.
- Produz: JSON `{ id, lead: {id, name}, booked_by: {id,name}, assigned_to: {id,name}, scheduled_at, duration_minutes, location, notes, status, outcome, canceled_reason, status_changed_at, can_edit, created_at, updated_at }`.
- Produz: `MeetingPolicy::Scope` — com `leads.read_all` ou `analytics.read_team`: todas; com `meetings.read`: `booked_by = eu OR assigned_to = eu OR lead.owner = eu`; senão nenhuma. `update?`/`status?` = `meetings.manage` e (agendou, executivo, dono do lead ou `leads.read_all`).
- Produz: `LeadPolicy` — `Scope` com `leads.read`: `owner_id = eu OR id IN (meetings.lead_id WHERE assigned_to_id = eu)`; `show?` igual; **novo** `editable?` (`leads.read_all` ou dono) usado por `update?`, `destroy?`. Quem tem só `meetings.read` (sem `leads.read`) também vê o lead das reuniões em que é executivo.

Histórico do lead (via `lead.record_history!`): `meeting_scheduled`, `meeting_rescheduled` (changeset `scheduled_at` antes/depois), `meeting_reassigned`, `meeting_held`, `meeting_no_show`, `meeting_canceled`; `metadata: { "meeting_id" => id }`. `held` atualiza `lead.last_activity_at`.

- [ ] **Passo 1: testes de modelo que falham:** uma só `scheduled` por lead; `assigned_to` precisa ser membro ativo; `duration_minutes` 5–480; `canceled` exige `canceled_reason`; `held`/`no_show` antes de `scheduled_at` → inválido; concluída não volta a `scheduled`.
- [ ] **Passo 2:** FAIL. **Passo 3:** migration + modelo; rollback/migrate. **Passo 4:** PASS.
- [ ] **Passo 5: request specs que falham** (org com `sdr`, `account_executive`, `sales_manager`, outro `sdr`):
  - SDR agenda para o executivo num lead seu → 201; histórico do lead tem `meeting_scheduled`; segunda reunião no mesmo lead → 422.
  - executivo: `GET /api/v1/leads/:id` do lead da reunião → 200; `PATCH` no lead → 403; reatribuir a reunião a outro executivo → o antigo recebe 404 no lead e o novo 200 (**Foco 5**); trocar o dono do lead mantém o acesso do executivo enquanto a reunião for dele.
  - executivo marca `held` com `outcome` depois do horário (`travel_to`) → 200; `last_activity_at` do lead atualizado.
  - outro SDR: lista não traz a reunião; `GET` → 404; `POST status` → 404 (`openapi: false`).
  - `GET /api/v1/meetings?from=2026-12-01&to=2026-12-31&status=held` filtra por `scheduled_at` no fuso.
  - isolamento entre organizações (`crm_tenant_isolation_spec`).
- [ ] **Passo 6:** FAIL. **Passo 7:** implementar. **Passo 8:** `bundle exec rspec` inteiro → PASS (mudança no `LeadPolicy`); OpenAPI; rubocop.
- [ ] **Passo 9: commit** `Sprint 3: reuniões e acesso do executivo ao lead`.

### Tarefa 6: Catálogo de indicadores e metas (backend)

**Arquivos:**
- Criar: `backend/app/services/analytics/metrics.rb` (catálogo), `backend/app/services/analytics/period.rb`
- Criar: `backend/db/migrate/20261205090300_create_goals.rb`, `backend/app/models/goal.rb`
- Criar: `backend/app/policies/goal_policy.rb`, `backend/app/serializers/goal_serializer.rb`
- Criar: `backend/app/services/goals/save.rb`, `backend/app/services/goals/copy_previous.rb`
- Criar: `backend/app/controllers/api/v1/goals_controller.rb`; rotas `resources :goals, only: %i[index create update destroy]` com `post :copy_previous, on: :collection`; `get "analytics/metrics"` devolvendo o catálogo
- Testes: `backend/spec/services/analytics/period_spec.rb`, `backend/spec/models/goal_spec.rb`, `backend/spec/requests/api/v1/goals_spec.rb`

**Interfaces:**
- Produz: `Analytics::METRICS` — hash ordenado `chave → { label:, owner: :booked_by|:assigned_to|:user }` com as chaves `activities calls meetings_booked meetings_held leads_converted meetings_received meetings_attended` e os rótulos do spec §4.
- Produz: `Analytics::Period.new(from:, to:, time_zone:)` (datas `Date`, `to` inclusivo) com `#range → Range<Time>` (`from.beginning_of_day...(to + 1).beginning_of_day` no fuso), `#week? / #month?` (verdadeiro quando o período é exatamente uma semana seg–dom ou um mês civil), `.parse(params, time_zone:)` que lança `ApplicationError` `validation_failed` para datas inválidas, `to < from` ou mais de 366 dias; padrão: mês atual. `Analytics::Period.for_goal(goal, time_zone:)`.
- Produz: `Goal` (`metric`, `period` em `%w[week month]`, `starts_on`, `target`, `user_id` xor `team_id`, `created_by_id`); validações: `starts_on` é segunda (week) ou dia 1 (month); `metric` no catálogo; alvo membro ativo ou equipe da organização. Único `(organization_id, COALESCE(user_id, team_id), metric, period, starts_on)` (índice por expressão). FK composta para `teams` com cascade.
- Produz: `GET /api/v1/goals?period=month&starts_on=2026-12-01` → metas do período (com `progress`, ver Tarefa 7). `POST /api/v1/goals/copy_previous { period:, starts_on: }` copia as metas do período anterior que ainda não existem no atual → `{ data: { copied: N } }`.
- Permissões: listar exige `teams.read` ou `analytics.read` (sem `analytics.read_team`, só as próprias metas e as da própria equipe); criar/editar/excluir/copiar exige `teams.manage`.

- [ ] **Passo 1: testes que falham:** `period_spec` — `Period.parse({from: "2026-11-01", to: "2026-11-30"}, time_zone: "America/Sao_Paulo").range` começa em `2026-11-01 03:00 UTC` e termina antes de `2026-12-01 03:00 UTC`; `month?` verdadeiro; 367 dias → erro; `to < from` → erro. `goal_spec` — `starts_on` numa quarta para `week` → inválido; `user_id` e `team_id` juntos → inválido; meta duplicada → inválida.
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar. **Passo 4:** PASS.
- [ ] **Passo 5: request specs que falham:** gestor cria meta mensal de `meetings_held` para um SDR e para uma equipe (201, auditoria não exigida); SDR lista e vê só a dele e a da equipe dele; SDR cria → 403 (`openapi: false`); `copy_previous` de dezembro copia as de novembro e é idempotente (segunda chamada `copied: 0`); `GET /api/v1/analytics/metrics` devolve as 7 chaves em ordem; isolamento (`openapi: false`).
- [ ] **Passo 6:** FAIL. **Passo 7:** implementar (`progress` fica `null` até a Tarefa 7). **Passo 8:** PASS + OpenAPI + rubocop.
- [ ] **Passo 9: commit** `Sprint 3: catálogo de indicadores e metas`.

### Tarefa 7: Indicadores (backend)

**Arquivos:**
- Criar: `backend/app/services/analytics/audience.rb`, `backend/app/services/analytics/counter.rb`, `backend/app/services/analytics/summary.rb`, `backend/app/services/analytics/productivity.rb`, `backend/app/services/analytics/goal_progress.rb`
- Criar: `backend/app/controllers/api/v1/analytics_controller.rb`; rotas `get "analytics/summary"`, `get "analytics/productivity"`
- Modificar: `backend/app/serializers/goal_serializer.rb` (`progress`, `percent`)
- Testes: `backend/spec/services/analytics/counter_spec.rb`, `backend/spec/requests/api/v1/analytics_spec.rb`

**Interfaces:**
- Consome: `Analytics::METRICS`, `Analytics::Period` (Tarefa 6); metadados de histórico (Tarefa 2); `Meeting` (Tarefa 5).
- Produz: `Analytics::Audience.new(membership:, team_id:, user_id:)` → `#user_ids` (Array ou `:all`), `#team?` e `#ignored_filters?`. Sem `analytics.read`: `ApplicationError::Forbidden`. Sem `analytics.read_team`: sempre `[eu]` e filtros ignorados (**Foco 4**).
- Produz: `Analytics::Counter.call(period:, user_ids:) → Hash{user_id => Hash{metric => Integer}}` — uma consulta agrupada por indicador (definições exatas no spec §4: atividades com tarefa só concluída por `completed_at`; `leads_converted` por `history_events` `action = 'stage_changed' AND metadata->>'to_kind' = 'won'` agrupado por `metadata->>'owner_id'`; `meetings_received` exclui `canceled`). Mais as chaves de carteira: `open_leads` (agora), `leads_received` (eventos `created`/`owner_changed` com `metadata->>'owner_id'` no período), `stale_leads` (em andamento com `COALESCE(last_activity_at, created_at) < agora - 7 dias`).
- Produz: `GET /api/v1/analytics/summary?from&to&team_id&user_id` → `{ data: { period: {from,to}, totals: {metric => n}, funnel: [{ stage: {id,name,kind,color}, count, value }], converted: n, lost: n, lost_reasons: [{ reason, count }] (até 5), meetings: { scheduled, held, no_show, canceled, attendance_rate|null } }, meta: { ignored_filters: bool } }`. Funil: leads em andamento **agora** por etapa, com donos na audiência.
- Produz: `GET /api/v1/analytics/productivity?...` → `{ data: [{ user: {id,name}, team: {id,name}|null, metrics: {...7 + open_leads, leads_received, stale_leads}, goals: [{ metric, target, progress, percent }] }] }`. Linhas: membros ativos em alguma equipe + qualquer usuário com número ≠ 0 (spec §5). `goals` só quando `period.week?` ou `period.month?` e há meta do usuário naquele período; senão `[]`.
- Produz: `Analytics::GoalProgress.call(goals, time_zone:)` → preenche `progress` (meta de equipe = soma dos membros atuais) e `percent` (inteiro, pode passar de 100). Usado pelo `GoalsController#index`.

- [ ] **Passo 1: testes que falham** em `counter_spec.rb` (fuso `America/Sao_Paulo`):
  - **Foco 3:** atividade em `2026-11-30 23:30 -03:00` conta em novembro e não em dezembro.
  - tarefa aberta não conta; tarefa concluída conta no dia de `completed_at`.
  - lead convertido conta para o dono do momento, mesmo trocado de dono depois.
  - reunião agendada em novembro e realizada em dezembro: `meetings_booked` em novembro (criação), `meetings_held` no mês de `scheduled_at`.
  - `meetings_received` ignora canceladas; `meetings_attended` só `held`, para o executivo.
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar `Counter`. **Passo 4:** PASS.
- [ ] **Passo 5: request specs que falham:**
  - gestor vê todos; filtro `team_id` restringe linhas e totais aos membros da equipe.
  - SDR com `team_id`/`user_id` de outro na URL → 200, só os próprios números, `meta.ignored_filters == true` (**Foco 4**).
  - **coerência com a lista:** `summary.meetings.held` para dez/2026 é igual a `GET /api/v1/meetings?from=2026-12-01&to=2026-12-31&status=held` → `meta.pagination.total`; `funnel` por etapa igual a `GET /api/v1/pipeline_stages` → `leads_count` com o mesmo escopo.
  - usuário removido da organização com atividade no período aparece com o nome (**Foco 1**).
  - `GET /api/v1/goals?period=month&starts_on=2026-12-01` traz `progress` e `percent`; meta da equipe soma os membros.
  - `viewer` (`analytics.read`) → 200 só dele; função sem `analytics.read` → 403 (`openapi: false`); isolamento.
- [ ] **Passo 6:** FAIL. **Passo 7:** implementar. Conferir o `EXPLAIN` das consultas com ~5 mil atividades e acrescentar índices na migration nova `20261205090400_add_analytics_indexes.rb` se houver `Seq Scan` em `activities`, `meetings` ou `history_events` (no mínimo `activities (organization_id, user_id, occurred_at)` e `history_events (organization_id, action, created_at)` para `subject_type = 'Lead'`).
- [ ] **Passo 8:** suíte inteira → PASS; OpenAPI; rubocop; brakeman.
- [ ] **Passo 9: commit** `Sprint 3: indicadores, produtividade e progresso das metas`.

### Tarefa 8: Tela Equipe SDR (`/equipe`)

**Arquivos:**
- Criar: `frontend/src/features/teams/api.ts` (`useTeams`, `useSaveTeam`, `useDeleteTeam`, `useGoals(period, startsOn)`, `useSaveGoal`, `useDeleteGoal`, `useCopyGoals`, `useMetrics`)
- Criar: `frontend/src/features/teams/TeamsPage.tsx` (abas Equipes e Metas, via `Tabs`), `frontend/src/features/teams/TeamFormDialog.tsx`, `frontend/src/features/teams/GoalsTab.tsx`, `frontend/src/features/teams/periods.ts`
- Modificar: `frontend/src/lib/types.ts` (`Team`, `Goal`, `MetricKey`, `Meeting`, `AnalyticsSummary`, `ProductivityRow`; `Organization.auto_assign_available`)
- Modificar: `frontend/src/app/navigation.ts` (tirar `sprint: 3` de Equipe SDR), `frontend/src/app/router.tsx` (rota `/equipe`, `teams.read`)
- Teste: `frontend/src/features/teams/TeamsPage.test.tsx`, `frontend/src/features/teams/periods.test.ts`

**Interfaces:**
- Produz: `periods.ts` — `type PeriodPreset = 'today' | 'last7' | 'week' | 'month' | 'last_month' | 'custom'`; `presetRange(preset, today: Date): { from: string; to: string }` (datas `YYYY-MM-DD`, semana de segunda a domingo); `goalPeriodStart(period: 'week'|'month', date: Date): string`. Usado também pelas Tarefas 10 e 11.

Modelo visual: `features/members/MembersPage.tsx` (lista + diálogo) e `features/pipeline/PipelineSettingsPage.tsx` (configuração com interruptores). Aba Equipes: cartão por equipe com membros, marca "recebe leads", selo "Equipe padrão" e "Distribuição automática"; ações só com `teams.manage`. Diálogo: nome, descrição, gestor, membros (seleção de membros ativos; quem já está em outra equipe aparece desabilitado com o nome da equipe), interruptores. Aba Metas: seletor semana/mês + navegação de período; tabela linhas = pessoas e equipes, colunas = indicadores; célula editável (com `teams.manage`) mostrando `progress / target`; botão "Copiar do período anterior".

- [ ] **Passo 1: testes que falham:** `periods.test.ts` — `presetRange('week', new Date('2026-12-03'))` → `{ from: '2026-11-30', to: '2026-12-06' }`; `presetRange('last_month', new Date('2026-01-15'))` → `{ from: '2025-12-01', to: '2025-12-31' }`. `TeamsPage.test.tsx` (com `fetch` mockado como em `ImportPage.test.tsx`): sem `teams.manage` não mostra "Nova equipe"; com 2 equipes renderiza os nomes e o selo "Equipe padrão"; membro de outra equipe aparece desabilitado no diálogo.
- [ ] **Passo 2:** `npx vitest run src/features/teams` → FAIL. **Passo 3:** implementar. **Passo 4:** PASS; `npm run lint && npm run typecheck`.
- [ ] **Passo 5:** ver a tela no navegador (`docker compose` já sobe front e back) com 3 equipes e 15 pessoas; print em `/tmp/claude-1000/s/916638438463/scratchpad/equipe.png`.
- [ ] **Passo 6: commit** `Sprint 3: tela de equipes e metas`.

### Tarefa 9: Distribuição na tela (lote, cadastro e importação)

**Arquivos:**
- Modificar: `frontend/src/features/crm/pages/LeadsPage.tsx` (modo lista: caixas de seleção, "selecionar todos desta página", barra de ações com contador)
- Criar: `frontend/src/features/crm/components/AssignLeadsDialog.tsx`
- Modificar: `frontend/src/features/crm/api.ts` (`useAssignLeads`)
- Modificar: `frontend/src/features/crm/forms/LeadFormDialog.tsx` (opção "Distribuir automaticamente" no seletor de responsável, quando `canAssign && organization.auto_assign_available`; aviso quando a resposta trouxer `meta.auto_assign === 'no_eligible_member'`)
- Modificar: `frontend/src/features/data/ImportPage.tsx` (mesma opção no "Responsável padrão"; envia `auto_assign: true` e omite `owner_id`)
- Modificar: `frontend/src/features/crm/components/RecordTimeline.tsx` (em `created` e `owner_changed`, mostrar "por distribuição automática" ou "em lote" conforme `metadata.via`; o `HistoryEventSerializer` já devolve `metadata` — conferir e incluir se não devolver)
- Testes: `frontend/src/features/crm/components/AssignLeadsDialog.test.tsx`, acréscimo em `frontend/src/features/data/ImportPage.test.tsx`

**Interfaces:**
- Consome: `POST /leads/assignments` (Tarefa 3), `useTeams` (Tarefa 8), `auto_assign` no cadastro e na importação (Tarefa 2).

Diálogo: escolha "Uma pessoa" (select de membros ativos) ou "Repartir entre a equipe" (select de equipes, com a prévia "38 leads → 4 pessoas, 9 a 10 cada" calculada no cliente a partir dos membros que recebem leads). Depois de confirmar: toast com o resumo `by_owner` e limpa a seleção. Barra de seleção só aparece com `leads.assign`.

- [ ] **Passo 1: testes que falham:** diálogo com 38 selecionados e equipe de 4 elegíveis mostra "38 leads → 4 pessoas, 9 a 10 cada"; com 0 elegíveis o botão fica desabilitado e explica o motivo; `ImportPage` com a opção "Distribuir automaticamente" envia `options.auto_assign === true` sem `owner_id`.
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar. **Passo 4:** PASS; lint; typecheck.
- [ ] **Passo 5:** no navegador, selecionar 50 leads e repartir entre uma equipe de 3; conferir as contagens na lista filtrada por responsável. Print em `/tmp/claude-1000/s/916638438463/scratchpad/distribuicao.png`.
- [ ] **Passo 6: commit** `Sprint 3: distribuição de leads na tela`.

### Tarefa 10: Reuniões na tela

**Arquivos:**
- Criar: `frontend/src/features/meetings/api.ts` (`useMeetings(filters)`, `useMeeting`, `useSaveMeeting`, `useChangeMeetingStatus`)
- Criar: `frontend/src/features/meetings/MeetingsPage.tsx` (abas Próximas e Todas), `frontend/src/features/meetings/MeetingFormDialog.tsx`, `frontend/src/features/meetings/MeetingStatusDialog.tsx`, `frontend/src/features/meetings/LeadMeetingsCard.tsx`, `frontend/src/features/meetings/labels.ts`
- Modificar: `frontend/src/features/crm/pages/LeadDetailPage.tsx` (incluir `LeadMeetingsCard`; esconder editar/excluir quando o lead só é visível por reunião — o `Lead` ganha `can_edit` no serializer **do backend**: incluir `can_edit` em `LeadSerializer` nesta tarefa, com teste em `spec/requests/api/v1/meetings_spec.rb`)
- Modificar: `frontend/src/features/crm/labels.ts` (rótulos `meeting_scheduled`, `meeting_rescheduled`, `meeting_reassigned`, `meeting_held`, `meeting_no_show`, `meeting_canceled`)
- Modificar: `navigation.ts` (tirar `sprint: 3` de Reuniões), `router.tsx` (`/reunioes`, `meetings.read`)
- Testes: `frontend/src/features/meetings/MeetingsPage.test.tsx`, `frontend/src/features/meetings/MeetingStatusDialog.test.tsx`

**Interfaces:**
- Consome: API de reuniões (Tarefa 5), `periods.ts` (Tarefa 8).
- Produz: `useMeetings` com os filtros do `MeetingsQuery`; `/reunioes?status=held&from=...&to=...&booked_by_id=...` reproduz o filtro pela URL (usado pelos links da Tarefa 11), seguindo `features/crm/useUrlFilters.ts`.

Modelo visual: `LeadsPage.tsx` (lista com filtros na URL) e `RecordTimeline.tsx` (diálogo de atividade). Próximas: agrupadas por dia ("Hoje", "Amanhã", data por extenso), no fuso da organização. Ações rápidas na linha: Realizada, Não compareceu, Cancelar (pede motivo), Reagendar. Realizada/Não compareceu ficam desabilitadas antes do horário. Campo de data e hora em horário local da organização.

- [ ] **Passo 1: testes que falham:** `MeetingStatusDialog` não envia cancelamento sem motivo; botões Realizada e Não compareceu desabilitados para reunião futura; `MeetingsPage` agrupa duas reuniões de hoje e uma de amanhã sob "Hoje" e "Amanhã"; com `?status=held` na URL o filtro vem marcado.
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar. **Passo 4:** PASS; lint; typecheck; `bundle exec rspec spec/requests/api/v1/meetings_spec.rb` (campo `can_edit`) + OpenAPI.
- [ ] **Passo 5:** no navegador, entrar como executivo e abrir o lead da reunião: vê o lead, não vê editar/excluir, marca como realizada. Print em `/tmp/claude-1000/s/916638438463/scratchpad/reunioes.png`.
- [ ] **Passo 6: commit** `Sprint 3: tela de reuniões e reuniões na ficha do lead`.

### Tarefa 11: Relatórios (`/relatorios`) e dashboard inicial

**Arquivos:**
- Criar: `frontend/src/features/analytics/api.ts` (`useAnalyticsSummary(filters)`, `useProductivity(filters)`)
- Criar: `frontend/src/features/analytics/ReportsPage.tsx`, `frontend/src/features/analytics/ReportFilters.tsx`, `frontend/src/features/analytics/FunnelChart.tsx`, `frontend/src/features/analytics/ProductivityTable.tsx`, `frontend/src/features/analytics/GoalBar.tsx`
- Modificar: `frontend/src/features/dashboard/DashboardPage.tsx` (cartões "Minhas metas", "Minhas reuniões de hoje", "Tarefas vencendo" para quem tem `analytics.read`)
- Modificar: `navigation.ts` (tirar `sprint: 3` de Relatórios; `summary` passa a "Funil, reuniões e produtividade por pessoa"), `router.tsx` (`/relatorios`, `analytics.read`)
- Testes: `frontend/src/features/analytics/ReportsPage.test.tsx`, `frontend/src/features/analytics/ProductivityTable.test.tsx`

**Interfaces:**
- Consome: `/analytics/summary`, `/analytics/productivity`, `/analytics/metrics` (Tarefas 6 e 7); `periods.ts` (Tarefa 8); `/reunioes?…` (Tarefa 10); `/leads?owner_id=…&pipeline_stage_id=…` (já existe).

Antes de escrever os gráficos, ler a skill `dataviz` (barras horizontais em CSS, sem biblioteca). Filtros na URL (`?preset=month&from=&to=&team_id=&user_id=`); equipe e pessoa só aparecem com `analytics.read_team`. Links: etapa do funil → `/leads?pipeline_stage_id=…` (com `owner_id` quando filtrado por pessoa); reuniões por situação → `/reunioes?status=…&from=…&to=…` (com `booked_by_id` quando filtrado). Tabela ordenável por qualquer coluna, pensada para 50+ linhas (cabeçalho fixo, sem paginação). Coluna de meta com `GoalBar` só quando o período é semana ou mês exatos. Dashboard: reaproveita `useGoals` e `useMeetings({ upcoming: 1 })` filtrando o dia.

- [ ] **Passo 1: testes que falham:** SDR não vê os seletores de equipe e pessoa; gestor vê; clicar no total de "Realizadas" navega para `/reunioes?status=held&from=2026-12-01&to=2026-12-31`; `ProductivityTable` ordena por `meetings_held` decrescente ao clicar no cabeçalho; `GoalBar` com 12/10 mostra "120%".
- [ ] **Passo 2:** FAIL. **Passo 3:** implementar. **Passo 4:** PASS; lint; typecheck; build.
- [ ] **Passo 5:** no navegador, com dados de exemplo (estender `db/seeds.rb` com equipes, reuniões e metas — 3 equipes, 15 pessoas, 200 leads, 60 reuniões), conferir que "Realizadas" no relatório bate com o total da lista em `/reunioes`. Prints de `/relatorios` e `/` em `/tmp/claude-1000/s/916638438463/scratchpad/relatorios.png` e `dashboard.png`.
- [ ] **Passo 6: commit** `Sprint 3: relatórios com filtros e indicadores no dashboard`.

### Tarefa 12: E2E, documentação e verificação final

**Arquivos:**
- Criar: `frontend/e2e/sdr-operations.spec.ts`
- Modificar: `docs/ROADMAP.md`, `docs/BUSINESS_RULES.md`, `docs/DATABASE.md`, `docs/API.md`, `docs/DECISIONS.md`, `README.md` (se mudar algo de uso)

E2E (modelo: `frontend/e2e/crm.spec.ts`): gestor cria equipe com 2 SDRs e liga a distribuição como padrão → importa CSV de 4 leads com "Distribuir automaticamente" → lista filtrada por cada SDR mostra 2 → SDR agenda reunião para o executivo → executivo entra, abre o lead pela reunião e marca como realizada → gestor define meta mensal de 1 reunião realizada para o SDR → `/relatorios` do mês mostra 1 realizada e 100% na meta.

Documentação:
- ROADMAP: Sprint 3 "Concluída" e seção "Sprint 3 — entregue" no formato da Sprint 2, com as limitações (composição atual da equipe para períodos passados; eventos de etapa antigos sem casamento de nome não contam como convertidos; números sem link nesta sprint; sem calendário externo).
- BUSINESS_RULES: seções Equipes, Distribuição, Reuniões, Metas e Indicadores.
- DATABASE: tabela "Sprint 3" com `teams`, `team_memberships`, `meetings`, `goals`, `organizations.default_team_id` e os metadados novos do histórico.
- API: endpoints novos.
- DECISIONS: ADR-017 rodízio com trava de linha; ADR-018 indicadores ao vivo; ADR-019 reunião como cadastro e acesso de leitura do executivo ao lead; ADR-020 uma equipe por pessoa e metas com composição atual.

- [ ] **Passo 1:** escrever o E2E. **Passo 2:** `cd frontend && npm run e2e` com a stack no ar → PASS (os E2E anteriores também).
- [ ] **Passo 3:** documentação.
- [ ] **Passo 4: verificação completa** (skill `verificacao-antes-de-concluir`): `cd backend && bundle exec rspec && OPENAPI=1 bundle exec rspec spec/requests && git diff --exit-code doc/openapi.yaml && bundle exec rubocop && bundle exec brakeman -q --no-pager --exit-on-warn`; `cd frontend && npm run lint && npm run typecheck && npm test && npm run build`. Tudo verde, com a saída lida.
- [ ] **Passo 5: commit** `Sprint 3: E2E e documentação`.
