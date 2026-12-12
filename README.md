# SalesFlow

Plataforma SaaS B2B de gestão de pré-vendas, operações SDR, prospecção multicanal e inteligência comercial com IA. Mercado inicial: Brasil.

**Estado atual:** Sprint 7 (Production Ready). O produto tem CRM com importação e exportação, equipes e distribuição de leads, reuniões, metas e relatórios, cadências e campanhas por e-mail e WhatsApp, caixa de entrada, copiloto de IA, tutoriais em cada tela, privacidade (LGPD) e planos com limites. Antes do primeiro cliente, siga a lista do [guia do piloto](docs/PILOT_GUIDE.md). O que cada sprint entregou está no [roteiro](docs/ROADMAP.md).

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

Usuários do seed (senha `salesflow-dev-123`): `owner@`, `admin@`, `gestor@`, `sdr@`, `ae@`, `leitor@salesflow.dev` — um para cada função padrão da organização "Demo Vendas". `owner@outra.dev` pertence a outra organização, útil para conferir o isolamento. O seed também cria 3 equipes, mais 11 SDRs e 2 executivos (`bruno.sdr@`, `marina.ae@`… `salesflow.dev`), 200 leads, 60 reuniões e metas do mês, para ver relatórios e listas no volume real. Para a Sprint 4 vêm contas **sandbox** de e-mail e WhatsApp (o e-mail cai no Mailpit, nada sai de verdade), 2 cadências, 2 campanhas com 80 inscrições em situações variadas, conversas na caixa de entrada e supressões.

Portas no host foram escolhidas para não colidir com serviços comuns: Postgres `5434`, Redis `6380`, API `3100`, Mailpit `8026`/`1026`. Para uma segunda stack ao lado (outra pasta de trabalho), troque o projeto e as portas por variável:

```bash
COMPOSE_PROJECT_NAME=salesflow_s4 SF_POSTGRES_PORT=5435 SF_REDIS_PORT=6381 SF_MAILPIT_PORT=8027 \
  SF_SMTP_PORT=1027 SF_BACKEND_PORT=3101 SF_FRONTEND_PORT=5174 docker compose up -d --build
```

### Comunicações: Sidekiq e tarefas periódicas

O Sidekiq precisa estar rodando para qualquer envio: entregas, leitura de respostas e o motor de cadência são jobs. As tarefas periódicas vêm do `sidekiq-cron` (carrega `backend/config/schedule.yml` ao subir o Sidekiq), a cada minuto: `Communications::SweepJob` (fila de mensagens, webhooks pendentes e leitura IMAP) e `Cadences::TickJob` (passos vencidos das campanhas).

| Variável | Para quê |
|---|---|
| `APP_URL` | Endereço da SPA (links dos e-mails, inclusive o de descadastro) |
| `API_URL` | Endereço público da API para o webhook do WhatsApp e o descadastro em um clique (padrão: `APP_URL`, mesma origem) |
| `WHATSAPP_API_URL` | Base da Graph API da Meta (padrão `https://graph.facebook.com/v21.0`) |
| `AR_ENCRYPTION_PRIMARY_KEY`, `AR_ENCRYPTION_DETERMINISTIC_KEY`, `AR_ENCRYPTION_KEY_DERIVATION_SALT` | Criptografam as credenciais das integrações; obrigatórias em staging e produção |
| `SMTP_HOST`, `SMTP_PORT`, `MAIL_FROM` | SMTP da aplicação (e-mails do sistema e contas sandbox) |

Para testar sem conta real, crie em Integrações uma caixa e um WhatsApp com o provedor **Sandbox**: o e-mail chega no Mailpit e a conversa oferece "Simular resposta".

### AI Copilot

A organização liga a IA em Configurações → Inteligência artificial. Os pedidos rodam na fila `ai` do Sidekiq; sem chave da Anthropic (ou com `AI_PROVIDER=sandbox`, padrão no Docker), o provedor **sandbox** responde com sugestões determinísticas, sem rede e sem custo.

| Variável | Para quê |
|---|---|
| `ANTHROPIC_API_KEY` | Chave da plataforma na Anthropic (sem ela, o sandbox responde) |
| `AI_PROVIDER` | `anthropic` (padrão) ou `sandbox`; no `docker compose` o padrão é `sandbox` |
| `AI_MODEL` | Modelo da Anthropic (padrão `claude-opus-5-5`); o preço por token fica em `backend/config/ai.yml` |
| `AI_MONTHLY_CREDITS` | Limite mensal padrão de cada organização, em créditos (padrão 3000; 1 crédito = US$ 0,01) |
| `AI_MONTHLY_CREDITS_MAX` | Teto da plataforma (padrão 10000); vale o menor entre ele e o teto do plano |

### Isolamento no banco, planos e produção

No Docker, a API e o Sidekiq rodam com `DATABASE_ROLE=salesflow_app`, o papel sujeito ao Row Level Security; migrations e seeds rodam como dono. Fora do Docker a variável é opcional: para rodar os testes como no CI, use `DATABASE_ROLE=salesflow_app bundle exec rspec`.

Trocar o plano de uma organização: `bin/rails 'plans:set[slug,growth]'`. Variáveis de produção, implantação, monitoramento e cópias: [docs/OPERATIONS.md](docs/OPERATIONS.md).

### Tutoriais

O "?" no topo de cada tela abre um tutorial em passos. O conteúdo fica em `frontend/src/features/tutorials/content.ts`, uma entrada por rota: tela nova precisa de uma entrada (o teste `tutorials.test.tsx` falha sem ela).

## Testes

```bash
cd backend  && bundle exec rspec && bundle exec rubocop && bundle exec brakeman -q
cd frontend && npm run lint && npm run typecheck && npm test
cd frontend && npm run e2e        # exige a stack rodando (Docker ou local)
# outra stack: E2E_BASE_URL=http://localhost:5174 MAILPIT_URL=http://localhost:8027 npm run e2e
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
- [Regras de negócio](docs/BUSINESS_RULES.md) · [Segurança e LGPD](docs/SECURITY.md) · [Retenção](docs/RETENTION.md) · [Resposta a incidentes](docs/INCIDENT_RESPONSE.md)
- [Operação](docs/OPERATIONS.md) · [Guia do piloto](docs/PILOT_GUIDE.md)
- [Decisões técnicas (ADRs)](docs/DECISIONS.md)
# salesflow
