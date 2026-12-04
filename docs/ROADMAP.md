# Roteiro

| Sprint | Escopo | Situação |
|---|---|---|
| 1 — Foundation | Rails, React, Docker, PostgreSQL, Redis, autenticação, organizações, memberships, permissões, layout, testes de isolamento | **Concluída** (ver abaixo) |
| 2 — CRM | Empresas, contatos, leads, importação CSV/XLSX, pipeline configurável, histórico, atividades, tags, exportação, OpenAPI | Próxima |
| 3 — SDR Operations | Equipes, distribuição manual/automática, metas, produtividade, dashboard com filtros, reuniões | — |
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

## Testes críticos — cobertura

| # | Teste | Situação |
|---|---|---|
| 1 | Organização A não acessa dados da B | ✅ request, model, FK e E2E |
| 2 | Sem permissão não acessa | ✅ request + policies + E2E |
| 3 | Descadastramento bloqueia comunicação | Sprint 4 |
| 4 | Resposta interrompe sequência | Sprint 4 |
| 5 | Webhook repetido não duplica | Sprint 4 |
| 6 | Falha de provedor tratada | Sprint 4 |
| 7 | IA não executa ação não autorizada | Sprint 5 |
| 8 | Job não roda com organização errada | ✅ `TenantJob` |
