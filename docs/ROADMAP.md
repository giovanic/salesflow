# Roteiro

| Sprint | Escopo | Situação |
|---|---|---|
| 1 — Foundation | Rails, React, Docker, PostgreSQL, Redis, autenticação, organizações, memberships, permissões, layout, testes de isolamento | **Concluída** (ver abaixo) |
| 2 — CRM | Empresas, contatos, leads, importação CSV/XLSX, pipeline configurável, histórico, atividades, tags, exportação, OpenAPI | **Concluída** (ver abaixo) |
| 3 — SDR Operations | Equipes, distribuição manual/automática, metas, produtividade, dashboard com filtros, reuniões | **Concluída** (ver abaixo) |
| 4 — Communications | Campanhas, cadências (motor Sidekiq com idempotência, horários, interrupções), e-mail, WhatsApp Cloud API, ligações, webhooks, caixa de entrada, supressão/consentimento, Transactional Outbox | — |
| 5 — AI Intelligence | Copilot (resumo, e-mail, qualificação, próxima ação, análise, insights, preparação de reunião), uso/limites, feedback | — |
| 6 — Production Ready | Billing e limites, RLS, monitoramento, performance, LGPD (titulares, retenção, incidentes), documentação, pilotos | — |

O cronograma é estimativa e será reavaliado ao fim de cada sprint e após a análise das integrações externas.

## Sprint 1 — entregue

- Cadastro, login, logout, recuperação de senha por e-mail.
- Organizações com onboarding em 2 passos (dados da empresa → convite da equipe), seletor de organização ativa, criação de organizações adicionais.
- Convites por e-mail (Sidekiq + SMTP), aceite por link com conta nova ou existente, reenvio e revogação.
- Membros: troca de função, suspensão, remoção, com guardas de último proprietário e anti-escalada.
- Funções padrão (6) e personalizadas com permissões configuráveis por catálogo.
- Auditoria com tela de consulta.
- Layout principal com navegação lateral completa (módulos futuros sinalizados), responsivo.
- Testes críticos 1, 2 e 8 automatizados (isolamento, permissões, contexto de jobs).

## Sprint 2 — entregue

- Empresas (CNPJ, domínio, segmento, porte, local), contatos (com **base legal LGPD obrigatória**) e leads ligados a contato e/ou empresa, com busca, filtros, paginação e tags.
- Pipeline configurável por organização: etapas em andamento, convertidas e descartadas; criar, renomear, colorir, reordenar e excluir movendo os leads. Organizações novas e existentes recebem 7 etapas padrão.
- Quadro de leads com arrastar e soltar (e lista com filtro por situação); descarte exige motivo.
- Visibilidade por dono: `leads.read` vê só os próprios leads, `leads.read_all` vê todos; atribuir ou trocar o responsável exige `leads.assign`.
- Atividades (ligação, e-mail, reunião, nota, tarefa com prazo) em lead, contato ou empresa.
- Histórico por registro (criação, campos alterados, mudança de etapa e de responsável, origem em importação).
- Importação CSV/XLSX em segundo plano: mapeamento de colunas com sugestão automática, pré-visualização das 20 primeiras linhas sem gravar, deduplicação (ignorar ou atualizar), relatório de erros por linha.
- Exportação CSV em segundo plano (mesmos filtros da tela), disponível por 24 h só para quem pediu, auditada.
- Especificação OpenAPI gerada dos request specs e servida em `GET /api/v1/openapi.yaml`.
- Nova permissão `crm.configure` (pipeline e tags), concedida a administrador e gestor comercial.
- E2E do fluxo completo do CRM (cadastro → quadro → atividade → descarte → importação → exportação).

Limitações conhecidas: um único pipeline por organização; mover lead pelo teclado só pela ficha do lead (o quadro usa arrastar e soltar); uma importação cujo job morra no meio fica "processando" até ser reiniciada manualmente.

## Sprint 3 — entregue

- Equipes (`/equipe`): cada pessoa em no máximo uma equipe, quem recebe leads, gestor informativo, equipe padrão e distribuição automática. Mudanças vão para a auditoria.
- Distribuição em lote na lista de leads (até 500 por vez): para uma pessoa ou repartida em rodízio entre quem recebe leads na equipe, com prévia antes de confirmar.
- Distribuição automática (rodízio com trava de linha) no cadastro de lead e na importação, para quem tem `leads.assign`. O histórico do lead diz se a atribuição foi automática ou em lote.
- Reuniões (`/reunioes`): agendar pela ficha do lead com o executivo responsável, reagendar, trocar o executivo, marcar realizada, não compareceu ou cancelada (com motivo). Próximas agrupadas por dia no fuso da organização; Todas com filtros na URL. O executivo vê o lead da reunião em modo leitura.
- Metas por pessoa ou equipe, semanais ou mensais, sobre 7 indicadores (inclusive dois do executivo), com cópia do período anterior.
- Relatórios (`/relatorios`): totais, funil por etapa, reuniões por situação e taxa de comparecimento, motivos de descarte e produtividade por pessoa (ordenável, com o progresso das metas). Filtros de período, equipe e pessoa na URL; quem não tem `analytics.read_team` vê só os próprios números. Etapas e reuniões levam à lista com o mesmo filtro.
- Dashboard inicial com minhas metas, minhas reuniões de hoje e tarefas vencendo.
- Seeds com 3 equipes, 15 pessoas, 200 leads, 60 reuniões e metas para ver as telas no volume real.
- E2E do fluxo: equipe → importação com distribuição automática → reunião → executivo marca realizada → meta → relatório.

Limitações conhecidas: o progresso de meta de equipe e os filtros por equipe usam quem está na equipe hoje, também para períodos passados; eventos de etapa anteriores à Sprint 3 só contam como convertidos quando o nome da etapa casou na migração de dados; convertidos, recebidos, leads parados e atividades ainda não levam a uma lista; sem integração com calendário externo nem visão de agenda semanal; reunião só é agendada pela ficha do lead.

## Testes críticos — cobertura

| # | Teste | Situação |
|---|---|---|
| 1 | Organização A não acessa dados da B | ✅ request, model, FK e E2E (inclui equipes, reuniões, metas, distribuição e indicadores) |
| 2 | Sem permissão não acessa | ✅ request + policies + E2E |
| 3 | Descadastramento bloqueia comunicação | Sprint 4 |
| 4 | Resposta interrompe sequência | Sprint 4 |
| 5 | Webhook repetido não duplica | Sprint 4 |
| 6 | Falha de provedor tratada | Sprint 4 |
| 7 | IA não executa ação não autorizada | Sprint 5 |
| 8 | Job não roda com organização errada | ✅ `TenantJob` |
