# SalesFlow

Plataforma SaaS B2B de gestão de pré-vendas, operações SDR, prospecção multicanal e inteligência comercial com IA. Mercado inicial: Brasil.

**Estado atual:** Sprint 3 (Operação SDR) — além da fundação multiempresa (autenticação, organizações, convites, membros, funções/permissões, auditoria) e do CRM (empresas, contatos, leads com quadro de pipeline configurável, atividades, histórico, tags, importação CSV/XLSX e exportação CSV), há equipes, distribuição de leads manual e automática, reuniões, metas, relatórios e dashboard com indicadores. Os demais módulos aparecem no menu como "em breve" e serão entregues conforme o [roteiro](docs/ROADMAP.md).

## Stack

| Camada | Tecnologias |
|---|---|
| Backend | Ruby 3.4, Rails 8.1 (API), PostgreSQL 16, Redis 7, Sidekiq 8, Pundit, acts_as_tenant, RSpec |
| Frontend | React 19, TypeScript, Vite 8, React Router 7, TanStack Query, Zustand, React Hook Form, Zod 4, Tailwind 4 |
| Testes | RSpec (backend), Vitest + Testing Library (unidade), Playwright (E2E) |
| Infra | Docker / Docker Compose, Mailpit (e-mail em dev), GitHub Actions |

## Como rodar

### Tudo no Docker

```bash
docker compose up --build
docker compose exec backend bin/rails db:seed   # dados de exemplo (opcional)
```

### Backend e frontend na máquina (infra no Docker)

```bash
bin/setup                                   # sobe Postgres/Redis/Mailpit, instala e prepara o banco
cd backend  && bin/rails server -p 3100     # API
cd backend  && bundle exec sidekiq -C config/sidekiq.yml
cd frontend && npm run dev                  # SPA
```

| Serviço | URL |
|---|---|
| Aplicação | http://localhost:5173 |
| API | http://localhost:3100/api/v1 (o Vite encaminha `/api`) |
| Prontidão | http://localhost:3100/health/ready |
| E-mails (Mailpit) | http://localhost:8026 |

Usuários do seed (senha `salesflow-dev-123`): `owner@`, `admin@`, `gestor@`, `sdr@`, `ae@`, `leitor@salesflow.dev` — um para cada função padrão da organização "Demo Vendas". `owner@outra.dev` pertence a outra organização, útil para conferir o isolamento. O seed também cria 3 equipes, mais 11 SDRs e 2 executivos (`bruno.sdr@`, `marina.ae@`… `salesflow.dev`), 200 leads, 60 reuniões e metas do mês, para ver relatórios e listas no volume real.

Portas no host foram escolhidas para não colidir com serviços comuns: Postgres `5434`, Redis `6380`, API `3100`, Mailpit `8026`/`1026`.

## Testes

```bash
cd backend  && bundle exec rspec && bundle exec rubocop && bundle exec brakeman -q
cd frontend && npm run lint && npm run typecheck && npm test
cd frontend && npm run e2e        # exige a stack rodando (Docker ou local)
```

A especificação OpenAPI (`backend/doc/openapi.yaml`, servida em `/api/v1/openapi.yaml`) é gerada dos request specs:

```bash
cd backend && OPENAPI=1 bundle exec rspec spec/requests
```

Depois de mudar o `Gemfile`, reconstrua as imagens (`docker compose build backend sidekiq`): o Sidekiq usa a própria imagem e não enxerga gems instaladas só no contêiner do backend.

## Estrutura

```
backend/            API Rails (monólito modular)
  app/models        entidades; Permissions = catálogo de permissões e funções padrão
  app/services      operações de domínio por módulo (identity/, organizations/, members/, roles/)
  app/policies      Pundit (nega por padrão)
  app/serializers   respostas JSON
  app/jobs          TenantJob = base de todo job com dados de organização
frontend/
  src/app           roteador, guardas, navegação, React Query
  src/components    ui/ (biblioteca de componentes) e layout/
  src/features      módulos funcionais (auth, onboarding, members, roles, organization, audit…)
  e2e/              Playwright
docs/               produto, arquitetura, banco, API, regras, segurança, roteiro e decisões
```

## Documentação

- [Produto (PRD)](docs/PRD.md) · [Roteiro](docs/ROADMAP.md)
- [Arquitetura](docs/ARCHITECTURE.md) · [Banco de dados](docs/DATABASE.md) · [API](docs/API.md)
- [Regras de negócio](docs/BUSINESS_RULES.md) · [Segurança e LGPD](docs/SECURITY.md)
- [Decisões técnicas (ADRs)](docs/DECISIONS.md)
# salesflow
