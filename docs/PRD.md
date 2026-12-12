# PRD — SalesFlow

## Problema

Operações de pré-vendas no Brasil costumam ser geridas em planilhas, CRMs genéricos e ferramentas de disparo isoladas. Gestores não enxergam produtividade por SDR, cadências não param quando o lead responde e o tratamento de dados pessoais (LGPD) fica sem registro.

## Proposta

Centralizar a operação SDR em uma plataforma: leads, equipes, campanhas, cadências multicanal, atividades, reuniões e indicadores, com IA como copiloto (sem envio autônomo no MVP).

## Público-alvo

1. Empresas B2B com equipes SDR/BDR.
2. Agências de marketing e vendas.
3. Consultorias comerciais.
4. Empresas de terceirização de pré-vendas (operam várias organizações-cliente — daí uma pessoa poder participar de várias organizações).
5. Empresas estruturando um departamento de prospecção.

## Perfis

| Perfil | Função padrão (`roles.key`) | Escopo |
|---|---|---|
| Platform Admin | `users.platform_admin` | Operação da plataforma (fora das organizações) |
| Organization Owner | `owner` | Tudo, inclusive cobrança e outros proprietários |
| Admin | `admin` | Tudo exceto cobrança |
| Sales Manager | `sales_manager` | Equipes, leads, campanhas, indicadores da equipe |
| SDR / BDR | `sdr` | Seus leads, conversas e reuniões |
| Account Executive | `account_executive` | Reuniões e oportunidades recebidas |
| Viewer | `viewer` | Somente leitura |

As permissões de cada função são configuráveis por organização, e é possível criar funções personalizadas.

## Critérios de conclusão do MVP

Os 20 critérios da especificação original (criar organização, convidar, equipes, empresas, contatos, importação, distribuição, pipeline, campanhas, cadências, e-mail, WhatsApp, ligações, reuniões, indicadores, Copilot, permissões, consumo, descadastramento e isolamento). O andamento de cada um está em [ROADMAP.md](ROADMAP.md).

## Planos (hipótese inicial)

STARTER R$ 197/mês · GROWTH R$ 397/mês · BUSINESS R$ 797/mês · ENTERPRISE sob consulta. Limites por usuários, leads, campanhas, consumo de IA, mensagens e integrações: os números estão em [BUSINESS_RULES.md](BUSINESS_RULES.md#planos-e-limites-sprint-7) e são a primeira proposta.
