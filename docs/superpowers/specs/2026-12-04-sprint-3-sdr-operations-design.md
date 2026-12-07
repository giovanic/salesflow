# Sprint 3 — Operação SDR: design

Data: 2026-12-04 · Situação: aprovado

## Intenção

O PRD diz que, hoje, o gestor de pré-vendas não enxerga a produtividade de cada SDR. A Sprint 3 entrega a camada de operação sobre o CRM da Sprint 2: organizar as pessoas em **equipes**, **distribuir** os leads (à mão ou automaticamente), registrar as **reuniões** que o SDR marca para o executivo de contas, definir **metas** e acompanhar **produtividade** e resultados num **dashboard com filtros**.

O escopo é o da linha da Sprint 3 no [ROADMAP](../../ROADMAP.md), inteiro. As metas e o dashboard cobrem todos os indicadores disponíveis, não um só.

## Metas, não metas e o que seria fracasso

**Metas**
- O gestor monta equipes, define quem recebe leads e liga a distribuição automática.
- Lead sem responsável (cadastro ou importação) cai sozinho numa pessoa, de forma justa e sem duplicar sob concorrência.
- O gestor redistribui leads em lote (selecionar → atribuir a uma pessoa ou repartir entre os membros de uma equipe).
- O SDR agenda reuniões para um executivo; os dois acompanham e registram o resultado (realizada, não compareceu, cancelada).
- Metas por pessoa ou por equipe, semanais ou mensais, para cada indicador do catálogo.
- O dashboard mostra os indicadores por período, equipe e SDR, com o progresso das metas.

**Não metas (ficam para depois)**
- Calendário externo (Google, Outlook), convite por e-mail da reunião, link de videochamada gerado: integrações, Sprint 4+.
- Indicadores de canal e de campanha (e-mails enviados por cadência, respostas, WhatsApp): Sprint 4. O menu de Relatórios menciona "conversão por campanha" e "desempenho por canal"; essas seções não entram agora.
- Regras de distribuição por critério (origem, segmento, estado → equipe), cotas e pesos por pessoa.
- Tabelas de totais pré-calculados; comparativo entre períodos; exportação dos relatórios.
- Pipelines por equipe (ADR-011 mantém um pipeline por organização).

**Seria fracasso, mesmo funcionando**
- Indicador que mostra para alguém números que a permissão dele não permite ver (um SDR enxergando a produtividade de outro).
- Dois leads criados ao mesmo tempo indo para a mesma pessoa em sequência, ou leads distribuídos para membro suspenso.
- Número do dashboard que leva a uma lista e não bate com ela (clicar em "12 reuniões realizadas" e ver outra quantidade).
- Período calculado em UTC em vez do fuso da organização (reunião às 22h do dia 31 contada no mês seguinte).

## Restrições (vindas do projeto)

- Toda tabela nova: `organization_id NOT NULL`, índices começando por `organization_id`, FKs compostas `(organization_id, x_id)`, `acts_as_tenant` (ADR-004), migrations reversíveis.
- Permissões do catálogo já existentes; **nenhuma permissão nova**: `teams.read`, `teams.manage` (equipes **e metas**), `leads.assign`, `meetings.read`, `meetings.manage`, `analytics.read` (os próprios indicadores), `analytics.read_team` (equipes e organização).
- Serializers PORO, request specs alimentando a OpenAPI (ADR-015), auditoria para eventos sensíveis, histórico do lead para o que muda no lead (ADR-012).
- Frontend sem biblioteca de componentes nem de gráficos (ADR-009): usar `src/components/ui` e copiar o markup das telas vizinhas (Leads, Membros, Pipeline).
- Respostas e textos em pt-BR.

## Abordagens consideradas

| Decisão | Considerado | Escolhido | Por quê |
|---|---|---|---|
| Distribuição automática | (a) rodízio por equipe; (b) regras por critério → equipe | **(a)** | Resolve o caso comum com uma configuração simples; (b) pede tela de regras com prioridade e conflitos e pode ser acrescentada sobre (a) depois. |
| Cálculo dos indicadores | (a) consulta direta nas tabelas; (b) totais diários por job | **(a)** | Sempre atualizado, nada para sincronizar, bate com as listas; o volume do MVP comporta. (b) fica para a Sprint 6 se as medições pedirem. |
| Reuniões | (a) cadastro próprio; (b) ampliar a atividade `meeting` | **(a)** | A reunião tem ciclo de vida (agendada → realizada/não compareceu/cancelada) e dois donos (SDR e executivo); a atividade continua como anotação. |

As três foram escolha do Claude, aprovadas pelo usuário.

## Design

### 1. Equipes

Tabelas:
- `teams`: `name` (único por organização, sem diferenciar maiúsculas), `description`, `manager_id` (usuário, opcional, precisa ser membro ativo), `auto_assign` (bool, padrão falso), `last_assigned_user_id` (ponteiro do rodízio), timestamps.
- `team_memberships`: `team_id`, `user_id`, `receives_leads` (bool, padrão verdadeiro), timestamps. Único por `(organization_id, user_id)`: **cada pessoa está em no máximo uma equipe**, para os totais por equipe não contarem a mesma pessoa duas vezes. O gestor da equipe pode não ser membro dela e pode gerir várias.
- `organizations.default_team_id` (opcional): equipe que recebe os leads sem responsável quando a distribuição automática está ligada.

Regras:
- Criar, editar, excluir equipe e mudar membros exige `teams.manage`; ver, `teams.read`.
- Só membros ativos entram numa equipe. Suspender ou remover alguém da organização tira a pessoa da equipe (remoção) ou a pula no rodízio (suspensão).
- Excluir equipe: os membros ficam sem equipe, as metas da equipe são apagadas, e se era a equipe padrão a organização fica sem padrão (distribuição automática desliga).
- Mudanças em equipes, membros, equipe padrão e distribuição vão para a **auditoria**.

### 2. Distribuição

**Manual**
- Na ficha (já existe) e **em lote** na lista de leads: selecionar leads → "Atribuir a" (uma pessoa) ou "Repartir entre a equipe" (rodízio entre os que recebem leads). Exige `leads.assign`. Um único endpoint `POST /leads/assignments` com `lead_ids` e `owner_id` **ou** `team_id`; limite de 500 leads por chamada; cada troca gera o `owner_changed` no histórico do lead (já existe) e o lote gera um registro na auditoria.
- A seleção em lote é pensada para 50–200 leads: "selecionar todos desta página", contador do selecionado e prévia do resultado ("38 leads → 4 pessoas, ~9–10 cada") antes de confirmar.

**Automática (rodízio)**
- Quando: lead criado **sem responsável** — no cadastro, quando quem cria escolhe "distribuir automaticamente" (opção nova no lugar de "eu mesmo", visível só se a organização tem equipe padrão com distribuição ligada), e na importação, para linhas sem e-mail de responsável e sem responsável padrão escolhido (nova opção no passo de configuração: "distribuir automaticamente").
- O padrão atual de "lead novo fica com quem criou" **não muda** para quem não escolhe distribuir.
- Acionar a distribuição automática exige `leads.assign`, como qualquer atribuição a outra pessoa hoje (`Crm::SaveLead`, `Imports::Configure`). Sem ela, a opção não aparece. *(Decisão do Claude: não abre um caminho novo para entregar lead a terceiros, e evita o SDR perder o acesso ao lead que acabou de criar.)*
- Como: `Distribution::RoundRobin.next_owner(team)` trava a linha da equipe (`SELECT … FOR UPDATE`), lista os membros da equipe com `receives_leads` e participação **ativa** na organização, ordena por `user_id` e escolhe o seguinte ao `last_assigned_user_id` (volta ao início no fim), grava o ponteiro na mesma transação do lead. Sem ninguém elegível, o lead fica sem responsável e a resposta avisa.
- A importação chama o rodízio linha a linha, cada uma na sua transação (como hoje), então a trava dura pouco.
- O histórico do lead registra `owner_changed` com `metadata.via = "auto_assign"` (ou `"bulk_assign"`), para diferenciar na linha do tempo.

### 3. Reuniões

Tabela `meetings`:
- `lead_id` (obrigatório), `booked_by_id` (SDR que agendou; padrão quem cria), `assigned_to_id` (executivo responsável, obrigatório, membro ativo), `scheduled_at`, `duration_minutes` (padrão 30; 5–480), `location` (texto livre: endereço ou link, até 500), `notes`, `status` (`scheduled`, `held`, `no_show`, `canceled`), `outcome` (texto do resultado), `canceled_reason`, `status_changed_at`, `created_by_id`, timestamps.
- Índices: `(organization_id, scheduled_at)`, `(organization_id, assigned_to_id, scheduled_at)`, `(organization_id, booked_by_id, scheduled_at)`, `(organization_id, lead_id)`.

Regras:
- Agendar e editar exige `meetings.manage` e poder ver o lead. Só uma reunião `scheduled` por lead de cada vez.
- Quem pode editar, reagendar, reatribuir, cancelar e marcar a situação (sempre com `meetings.manage`): quem agendou, o executivo responsável, o dono do lead e quem tem `leads.read_all`. *(Decisão do Claude: um só conjunto de pessoas para todas as ações, mais simples de testar e de explicar.)* Marcar `held` ou `no_show` só depois do horário de início. Cancelar exige motivo.
- Agendar reunião **não** move o lead de etapa. *(Decisão do Claude: o pipeline é configurável e a etapa "Reunião agendada" pode não existir; mover continua manual.)*
- Reagendar = editar `scheduled_at` de uma reunião `scheduled` (fica no histórico); reunião já concluída não volta a `scheduled`.
- Cada criação, reagendamento e mudança de situação gera evento no **histórico do lead** (`meeting_scheduled`, `meeting_rescheduled`, `meeting_held`, `meeting_no_show`, `meeting_canceled`) e atualiza a "última atividade" do lead quando realizada.
- **Visibilidade:** com `meetings.read` a pessoa vê as reuniões que agendou, de que é a responsável ou dos leads de que é dona (coerente com quem pode agir sobre elas); com `leads.read_all` (ou `analytics.read_team`), todas. **O executivo responsável passa a ver (só leitura) o lead da reunião**, mesmo sem ser o dono do lead, enquanto houver reunião dele naquele lead, em qualquer situação — é o que torna a passagem SDR → executivo útil. Isso muda o escopo do `LeadPolicy` e precisa de teste de isolamento e de permissão.
- Datas exibidas e filtradas no fuso da organização.

Telas:
- `/reunioes`: abas **Próximas** (agrupadas por dia) e **Todas** (lista paginada com filtros: período, situação, SDR, executivo), ações rápidas de situação na linha. Visão de agenda semanal fica fora.
- Na ficha do lead: bloco "Reuniões" com agendar, próxima reunião em destaque e histórico.

### 4. Metas

Catálogo fixo no código (`Analytics::METRICS`), como as permissões:

| Chave | Nome | Atribuído a | Data que conta |
|---|---|---|---|
| `activities` | Atividades registradas (ligação, e-mail, WhatsApp, reunião, nota; tarefa só concluída) | `activities.user_id` | `occurred_at` (tarefa: `completed_at`) |
| `calls` | Ligações | idem, `kind = call` | `occurred_at` |
| `meetings_booked` | Reuniões agendadas | `booked_by_id` | `created_at` da reunião |
| `meetings_held` | Reuniões realizadas | `booked_by_id` | `scheduled_at`, situação `held` |
| `leads_converted` | Leads convertidos | dono do lead no momento da conversão | entrada numa etapa `won` |
| `meetings_received` | Reuniões recebidas (executivo) | `assigned_to_id` | `scheduled_at`, qualquer situação exceto `canceled` |
| `meetings_attended` | Reuniões realizadas como executivo | `assigned_to_id` | `scheduled_at`, situação `held` |

Os dois últimos dão ao executivo de contas números e metas próprios; usam as mesmas consultas das reuniões, trocando a pessoa. *(Escolha do usuário.)*

Para `leads_converted`, o evento `stage_changed` do histórico passa a guardar `metadata.to_kind` e `metadata.owner_id`; a contagem lê esses eventos (imutáveis), não o estado atual do lead. Eventos anteriores à Sprint 3 não têm esses campos e não contam (ver "decisões do builder").

Tabela `goals`: `metric` (do catálogo), `period` (`week` ou `month`), `starts_on` (segunda-feira ou dia 1, no fuso da organização), `target` (inteiro > 0), `user_id` **ou** `team_id` (check: exatamente um), `created_by_id`. Único por `(organization_id, alvo, metric, period, starts_on)`.

- Criar e editar exige `teams.manage`. A meta da equipe tem alvo próprio; o **progresso** é a soma dos resultados de quem está na equipe **hoje**, também para períodos passados. *(Decisão do Claude: não guardamos o histórico de composição das equipes; limitação documentada.)*
- O `manager_id` da equipe é só informativo nesta sprint: não dá permissão nenhuma.
- Tela "copiar metas do período anterior" para não redigitar todo mês.
- O progresso é sempre calculado na hora (nada é gravado), pela mesma consulta do dashboard.

### 5. Indicadores e dashboard

Um serviço de consulta, `Analytics::Report`, recebe `from`, `to` (datas no fuso da organização), `team_id`, `user_id` e o usuário que pergunta, e devolve os totais do catálogo por pessoa, mais:
- **Funil do pipeline**: leads em andamento por etapa hoje (contagem e valor estimado), convertidos e descartados no período (eventos `stage_changed`), com os motivos de descarte mais comuns.
- **Carteira por SDR**: leads em andamento, leads recebidos no período (`owner_changed` + criação), leads sem atividade há mais de 7 dias.
- **Reuniões**: agendadas, realizadas, não compareceu, canceladas e taxa de comparecimento (`held / (held + no_show)`).

Escopo por permissão (aplicado no servidor, antes de qualquer filtro):
- `analytics.read` sem `analytics.read_team`: só os próprios números; filtros de equipe e SDR ficam escondidos e são ignorados no servidor.
- `analytics.read_team`: toda a organização, com filtros de equipe e SDR.

Endpoints: `GET /analytics/summary` (totais e funil) e `GET /analytics/productivity` (linha por pessoa, com metas e progresso). Filtro de período: hoje, últimos 7 dias, semana atual, mês atual, mês anterior, personalizado (máximo 366 dias).

Telas:
- `/relatorios`: barra de filtros (período, equipe, SDR) refletida na URL; cartões de totais; funil por etapa (barras horizontais em CSS); tabela de produtividade por pessoa ordenável, com barra de progresso de cada meta. Os números que já têm lista equivalente levam a ela filtrada: leads por etapa e por responsável, e reuniões por situação, período e pessoa. Os demais (convertidos, recebidos, sem atividade, atividades) não viram link nesta sprint: nada de filtros novos baseados em histórico nem lista de atividades da organização. A coerência deles é garantida por teste. *(Decisão do Claude.)*
- Linhas da tabela por pessoa: membros ativos que estão em alguma equipe, mais qualquer membro com número diferente de zero no período. *(Decisão do Claude: as funções são personalizáveis, então não há como saber quem "é SDR" pela função.)*
- `/equipe`: abas **Equipes** (criar, membros, quem recebe leads, distribuição automática, equipe padrão) e **Metas** (por período, por pessoa e por equipe, copiar do período anterior).
- **Dashboard inicial (`/`)**: para quem tem `analytics.read`, entram "Minhas metas" (progresso do período), "Minhas reuniões de hoje" e "Tarefas vencendo". O checklist de primeiros passos continua.

### Testes

- Request specs de todos os endpoints novos (OpenAPI), com casos negativos de permissão e **isolamento entre organizações** para equipes, metas, reuniões, distribuição e indicadores (teste crítico 1 e 2).
- Model specs das regras (uma equipe por pessoa, uma reunião agendada por lead, transições de situação, check de meta).
- Rodízio: distribuição justa em sequência, pula suspensos e quem não recebe leads, e teste de concorrência (duas threads criando leads ao mesmo tempo não repetem a pessoa).
- Indicadores: fixture com datas nas bordas do período no fuso `America/Sao_Paulo`; o número do relatório é igual à contagem da lista filtrada.
- Visibilidade: SDR não vê números nem reuniões de outro; executivo vê o lead da própria reunião e perde o acesso quando a reunião é reatribuída a outro executivo.
- Vitest nas telas novas; E2E do fluxo: criar equipe → ligar distribuição → importar leads → conferir a distribuição → agendar e realizar reunião → definir meta → ver o progresso no relatório.

### Documentação

Atualizar ROADMAP (Sprint 3 entregue), BUSINESS_RULES (equipes, distribuição, reuniões, metas, indicadores), DATABASE, API, DECISIONS (ADRs: rodízio com trava, indicadores ao vivo, reunião como cadastro e acesso do executivo ao lead, uma equipe por pessoa) e README se mudar algo de uso.

## Decisões deixadas ao builder

- Nomes de classes, serviços e componentes; divisão em arquivos.
- Formato exato do JSON dos indicadores (seguindo as convenções de `docs/API.md`).
- Se vale preencher `metadata.to_kind` e `metadata.owner_id` nos eventos de etapa já existentes (migration de dados casando o nome da etapa) — fazer se for simples e seguro.
- Índices extras, depois de olhar o `EXPLAIN` das consultas do relatório com uns milhares de linhas.
