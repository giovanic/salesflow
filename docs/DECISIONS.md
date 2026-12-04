# Decisões técnicas (ADRs)

Formato curto: contexto → decisão → consequências. Decisões marcadas *(confirmar)* foram tomadas por serem reversíveis e não bloquearem a Sprint 1, mas merecem validação.

## ADR-001 — Monólito modular com namespaces por domínio

Contexto: MVP com uma equipe pequena; a especificação proíbe microsserviços.
Decisão: um app Rails; módulos como namespaces em `app/services/<módulo>`, `app/queries/<módulo>` etc. Modelos ficam no namespace raiz (`User`, `Organization`) por legibilidade.
Consequências: deploy único e simples. Se os limites entre módulos começarem a vazar, avaliar `packwerk`.

## ADR-002 — Sessão por cookie httpOnly com tabela de sessões *(confirmar)*

Contexto: SPA própria, sem apps móveis no MVP.
Decisão: cookie assinado `sf_session` apontando para uma linha de `sessions`. SPA e API na mesma origem (proxy do Vite em dev, nginx em produção).
Alternativa descartada: JWT no `localStorage` — exposto a XSS e difícil de revogar.
Consequências: logout e troca de senha revogam no servidor. Uma API pública para terceiros (integrações) precisará de tokens de API próprios, por organização (Sprint 4+).

## ADR-003 — Organização ativa na sessão, não na URL nem em cabeçalho

Decisão: `sessions.current_organization_id`, trocado por `PUT /session` com validação do vínculo. Rotas não carregam o slug.
Consequências: impossível "trocar de tenant" mudando um parâmetro. Duas abas com organizações diferentes compartilham a mesma organização ativa (aceitável no MVP; revisitar se as terceirizadoras pedirem).

## ADR-004 — acts_as_tenant com `require_tenant`; RLS na Sprint 6 *(confirmar)*

Contexto: a especificação pede RLS "quando aplicável". RLS exige um papel de banco sem privilégio de dono, `SET LOCAL` por transação (inclusive em jobs) e cuidado com pool de conexões.
Decisão: na Sprint 1, isolamento por aplicação em camadas (escopo automático que **falha** sem tenant, policies, FKs compostas, `TenantJob`) e testes. RLS entra na Sprint 6, quando o volume de tabelas de negócio justifica a complexidade e dá para medir o impacto.
Consequências: risco residual documentado em SECURITY.md. Toda tabela nova já nasce com `organization_id NOT NULL` e índice, prontas para RLS.

## ADR-005 — Permissões por catálogo no código, funções por organização no banco

Decisão: o catálogo (`Permissions::CATALOG`) vive no código, porque cada permissão corresponde a uma verificação implementada; as funções (subconjuntos) ficam em `roles.permissions` por organização. A função de proprietário recebe automaticamente as permissões novas.
Consequências: adicionar permissão = deploy. As organizações existentes não ganham a permissão nova nas funções padrão automaticamente (exceto proprietário); uma migration de dados cuida disso quando necessário.

## ADR-006 — Serializers sem gem

Decisão: POROs (`ApplicationSerializer.one/many`). Menos dependências e saída explícita.
Consequências: sem DSL; se as respostas ficarem complexas, reavaliar `alba`.

## ADR-007 — Rails 8.1 / Ruby 3.4.13 / React 19 / Vite 8

Decisão: versões estáveis mais recentes disponíveis. Rails 8 traz `rate_limit`, `authenticate_by`, `normalizes` e token de redefinição de senha, o que evita gems (Devise, Rack::Attack).
Consequências: Solid Queue/Cache/Cable do Rails 8 foram **desligados** — a especificação define Sidekiq e Redis.

## ADR-008 — Token de convite gerado dentro do job

Decisão: o convite é criado com um token descartável; o `InvitationDeliveryJob` gera o token definitivo, grava o resumo e envia o e-mail. Reenviar repete o processo.
Consequências: o token em claro nunca fica no Redis. Reenviar invalida o link anterior (comportamento desejado).

## ADR-009 — Dependências de frontend

Adicionadas além da stack pedida: `lucide-react` (ícones), `@hookform/resolvers` (ponte RHF↔Zod). Sem biblioteca de componentes externa: os componentes base estão em `src/components/ui`, e o modal usa `<dialog>` nativo (foco preso e Esc sem dependência). Lint com `oxlint` (padrão do template do Vite).

## ADR-010 — Gems de backend além da stack pedida

`acts_as_tenant` (ADR-004), `rails-i18n` (mensagens pt-BR), `rack-cors` (só ativo com `CORS_ORIGINS`), `shoulda-matchers` (teste).
