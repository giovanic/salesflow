# Sprint 7.1 — LGPD: titulares, retenção e incidentes (design)

Data: 2026-12-10 · Situação: decisões do Claude (o usuário pediu para seguir com as escolhas dele)

## Intenção

A Sprint 7 (Production Ready) prepara o SalesFlow para receber dados reais de pilotos. Ela foi dividida em quatro
entregas: **7.1 LGPD**, 7.2 endurecimento (RLS, monitoramento, performance), 7.3 planos e limites e 7.4
documentação e pilotos. Esta é a 7.1. Ela fecha os três itens que o `SECURITY.md` deixou "planejados":

- **solicitações de titulares** (LGPD art. 18): a pessoa cujo dado está no CRM pede acesso, correção, exclusão ou
  que não seja mais contatada. A organização cliente é a controladora e quem atende; o SalesFlow é o operador e dá
  a ferramenta para atender no prazo, sem caçar o dado em seis telas;
- **retenção**: dado que não serve mais sai do banco sozinho (pedidos de IA, payloads de webhook, arquivos de
  importação, sessões, convites), e a organização pode ligar a anonimização de contatos parados;
- **incidentes** (art. 48 e Resolução CD/ANPD nº 15/2024): registro do incidente pela organização com os prazos de
  comunicação, e o plano de resposta da plataforma em documento.

## Metas, não metas e o que seria fracasso

**Metas**
- Registro de solicitações de titulares com tipo, prazo de 15 dias, situação e resposta, aberto por
  `/configuracoes/privacidade` ou pela ficha do contato.
- Localizar tudo o que a organização tem sobre um titular, pelo e-mail ou telefone, e gerar o **relatório de
  acesso** (legível e em JSON).
- **Anonimizar** um titular: o dado pessoal some de todas as tabelas, os números da operação continuam contando e o
  endereço continua bloqueado para comunicações (sem ficar guardado em claro).
- **Oposição**: "não quero mais ser contatado" vira supressão em todos os canais e para as cadências, pelo serviço
  que já existe.
- Retenção automática diária com prazos fixos para dados técnicos e configuráveis para o que é decisão do
  controlador.
- Registro de incidentes com prazo de 3 dias úteis para comunicar a ANPD e os titulares.
- Plano de resposta a incidentes da plataforma em `docs/INCIDENT_RESPONSE.md`.

**Não metas (ficam para depois)**
- Portal público para o titular abrir a solicitação sozinho. A solicitação chega ao encarregado (DPO) da
  organização por e-mail, telefone ou formulário dele, e é registrada aqui.
- Verificação de identidade do titular pelo sistema. O encarregado confere fora e marca "identidade conferida".
- Dados de empresas (pessoa jurídica não é titular). Telefone ou e-mail de empresa que sejam de uma pessoa entram
  pelo contato dela.
- Apagar o dado de backups do banco (fica no plano de retenção da infraestrutura, documentado).
- Aviso de incidente da plataforma para todas as organizações pelo sistema (vai por e-mail, pelo plano).
- Correção automática: corrigir é editar o contato pela tela de sempre; a solicitação só registra o atendimento.

**Seria fracasso, mesmo funcionando**
- Depois da anonimização, o nome, e-mail, telefone ou texto de mensagem do titular continuar em qualquer tabela
  (inclusive histórico, auditoria, mensagens, pedidos de IA, reuniões, atividades).
- Titular anonimizado voltar a receber e-mail, WhatsApp ou ligação, inclusive se for importado de novo.
- Anonimização derrubar relatórios, metas ou o funil (leads e reuniões somem dos números).
- Anonimizar por engano: sem confirmação explícita, sem a identidade conferida, ou de outra organização.
- Relatório de acesso visível para quem não tem `privacy.manage`, ou disponível para sempre.
- A retenção apagar dado de outra organização, ou rodar sem tenant.

## Restrições (vindas do projeto)

- Tabelas novas: `id: :uuid`, `organization_id NOT NULL`, índice único `(organization_id, id)`, índices começando por
  `organization_id`, FKs compostas, `acts_as_tenant`, migrations reversíveis.
- **Nenhuma permissão nova**: `privacy.manage` já descreve "solicitações de titulares (LGPD)" e está com
  proprietário, administrador e gestor comercial.
- Jobs com dados da organização herdam `TenantJob`; tarefas periódicas no `config/schedule.yml` (sidekiq-cron).
- Serializers PORO, request specs alimentando a OpenAPI, auditoria para eventos sensíveis.
- Frontend sem biblioteca nova (ADR-009), markup copiado de telas vizinhas, pt-BR. Toda tela nova ganha tutorial
  (`features/tutorials/content.ts`), regra da Sprint 6.

## Abordagens consideradas (todas escolha do Claude)

| Decisão | Considerado | Escolhido | Por quê |
|---|---|---|---|
| Exclusão a pedido do titular | (a) **anonimizar**: apagar o dado pessoal e manter os registros com marcador; (b) apagar contato, leads e tudo o que depende deles; (c) só marcar "excluído" e esconder | **(a)** | (b) tira leads, reuniões e atividades dos relatórios e metas da Sprint 3 e quebra FKs de mensagens e inscrições. (c) não atende a LGPD. Dado anonimizado não é dado pessoal (art. 12), então manter o registro sem a pessoa é permitido. |
| Supressão depois da exclusão | (a) manter o bloqueio guardando só o **resumo HMAC** do endereço; (b) manter o endereço em claro (base: exercício regular de direitos); (c) apagar a supressão | **(a)** | (c) deixa o titular voltar a receber mensagens se for importado de novo. (b) guarda o que ele pediu para apagar. Com HMAC (chave da aplicação, por organização), a checagem continua funcionando e o endereço não fica legível. |
| Onde atender | (a) seção nova dentro de `/configuracoes/privacidade` com abas (Solicitações, Incidentes, Retenção, Descadastros); (b) módulo próprio no menu lateral | **(a)** | Quem atende é o encarregado ou o administrador, não o SDR. A página de privacidade já existe e já exige `privacy.manage`. |
| Relatório de acesso | (a) gerado em job, HTML legível + JSON, por 7 dias, só para `privacy.manage`, download auditado; (b) PDF (biblioteca nova); (c) tela no app | **(a)** | O HTML imprime como PDF no navegador sem gem nova; o JSON atende a portabilidade. Mesmo padrão das exportações da Sprint 2. |
| Retenção | (a) prazos fixos para dados técnicos + configuração da organização para dados de negócio, com prévia; (b) tudo configurável; (c) tudo fixo | **(a)** | Payload de webhook e sessão expirada não são decisão comercial. Por quanto tempo guardar um prospect parado é decisão do controlador, e por isso começa desligado. |
| Incidentes | (a) registro por organização + plano da plataforma em documento; (b) só documento; (c) módulo de plataforma que avisa as organizações | **(a)** | O controlador precisa provar à ANPD o que fez e quando (art. 48 e registro obrigatório da Res. 15/2024). O aviso da plataforma às organizações é raro e vai por e-mail, pelo plano. |

## Design

### 1. Solicitações de titulares (`privacy_requests`)

- Colunas: `kind` (`access`, `correction`, `deletion`, `opposition`, `information`), `status` (`open`,
  `in_progress`, `completed`, `rejected`), `subject_name`, `subject_email`, `subject_phone` (como o titular se
  identificou), `received_at`, `received_via` (`email`, `phone`, `form`, `other`), `due_on` (recebimento + 15 dias
  corridos, art. 19 II), `identity_verified_at` + `identity_verified_by_id`, `contact_ids` (uuid[] dos contatos
  localizados), `notes`, `response` (texto enviado ao titular), `rejection_reason`, `completed_at`,
  `completed_by_id`, `created_by_id`, `report_expires_at` + anexos `report_html` e `report_json`.
- Tipos e o que cada um faz:
  - **acesso** e **informação** (art. 18 I, II, VII): localizar → gerar relatório. O relatório inclui a seção
    "Com quem compartilhamos" (provedor de e-mail da organização, Meta/WhatsApp se houver conta, Anthropic se a IA
    estiver ligada).
  - **correção** (art. 18 III): link para a ficha do contato; a solicitação guarda a nota do que foi corrigido.
  - **exclusão** (art. 18 VI): localizar → anonimizar (seção 2).
  - **oposição** (art. 18 §2 e revogação de consentimento): supressão em e-mail, WhatsApp e ligação para todos os
    endereços do titular e consentimento `opted_out`, por `Privacy::Suppress` (que já interrompe cadências).
- **Localizar** (`Privacy::LocateSubject`): por e-mail (minúsculas) e telefone (E.164) procura contatos,
  mensagens (`to_address`/`from_address`) cujo contato bate, supressões e convites não aceitos. Devolve a lista de
  contatos com leads, conversas, reuniões e contagens, para o encarregado marcar quais são o titular.
- Ações exigem `identity_verified_at` para gerar relatório, anonimizar ou suprimir. Anonimizar exige digitar o nome
  do contato na confirmação. Tudo auditado (`privacy_request.created`, `.identity_verified`, `.report_generated`,
  `.report_downloaded`, `.subject_anonymized`, `.subject_suppressed`, `.completed`, `.rejected`).
- O sistema não envia nada ao titular: o encarregado responde pelo canal em que recebeu, cola a resposta em
  `response` e anexa o relatório, se for o caso. Rejeitar exige motivo (ex.: identidade não confirmada).
- Prazo: lista ordenada por `due_on`, com "vence em N dias" e "atrasada" em vermelho; contador de abertas no menu
  de configurações.

### 2. Anonimização (`Privacy::AnonymizeSubject`)

Numa transação, por contato marcado, **sem** gravar histórico (o `TracksHistory` é desligado durante a
anonimização; senão o próprio evento guardaria os valores antigos):
- **contato**: nome vira "Titular removido #<6 primeiros do id>", `email`, `phone`, `phone_e164`, `job_title`,
  `linkedin_url`, `notes` e `source` viram nulos; coluna nova `anonymized_at`. Consentimentos apagados. Tags
  removidas.
- **leads do contato**: `notes` e `lost_reason` (texto livre) limpos; etapa, valor, responsável e datas ficam
  (relatórios e metas continuam contando). Inscrições em cadência ativas param com motivo `privacy`.
- **atividades, reuniões** dos leads e do contato: `subject`, `body`, `outcome`, `notes`, `location`,
  `canceled_reason` viram "[removido]" quando preenchidos; tipo, datas e pessoas ficam.
- **conversas e mensagens** do contato: `subject`, `body`, `template_params`, `to_address`, `from_address` e
  `error_message` viram nulos/"[removido]"; conversa fechada. Situação, canal e datas ficam (indicadores de
  mensagens).
- **histórico** (`history_events`) do contato e dos leads: `changeset` e `metadata` viram `{}` (a linha do tempo
  mostra "alteração (dados removidos)").
- **auditoria**: nos registros cujo `auditable` é o contato ou um dos leads, os valores do `changeset` viram
  "[removido]" (mantendo as chaves). É a única escrita em `audit_logs` fora da criação, feita por SQL direto e
  registrada como `privacy_request.subject_anonymized` com contagens, sem nome.
- **pedidos de IA** dos leads e das conversas: `result`, `params` e `feedback_comment` nulos.
- **supressões** dos endereços do titular: `address` vira nulo e a coluna nova `address_digest` guarda o HMAC-SHA256
  (chave derivada de `secret_key_base` + `organization_id`) do endereço normalizado. Se não havia supressão, cria
  uma por canal/endereço com motivo novo `erasure`. A validação passa a exigir `address` **ou** `address_digest`;
  a aba Descadastros mostra "Endereço removido (titular anonimizado)" nessas linhas e não deixa removê-las. `Suppression.suppressed?` passa a checar endereço **ou**
  resumo; toda supressão nova grava o resumo também (backfill na migration). Assim, contato importado de novo com o
  mesmo e-mail continua bloqueado.
- **webhook_events** e **arquivos de exportação** não são varridos: caem pela retenção (30 dias e 24 h),
  documentado no relatório de atendimento.
- Contato anonimizado: não editável, não exportado, não entra em campanha, some da busca por e-mail/telefone e
  aparece na lista com o selo "Anonimizado". A ficha mostra só a situação.

### 3. Retenção (`Privacy::RetentionJob`, diário às 03:00 no fuso UTC, por organização)

Fixos (não configuráveis):

| Dado | Prazo | O que acontece |
|---|---|---|
| `webhook_events.payload` | 30 dias | payload vira `{}` |
| Arquivo e `row_errors` de importação | 30 dias após terminar | arquivo apagado, erros viram `[]` |
| Sessões expiradas | 30 dias após expirar | apagadas (tabela global, job próprio sem tenant) |
| Convites aceitos, revogados ou vencidos | 90 dias | `email` vira nulo |
| Relatórios de acesso | 7 dias | arquivos apagados |
| Auditoria | 5 anos | apagada |
| Solicitações de titulares e incidentes concluídos | 5 anos após concluir | apagados (prova de atendimento até lá, art. 16 I) |

Configuráveis pela organização (Retenção, em `organizations.settings["retention"]`, auditado):

| Dado | Padrão | Faixa |
|---|---|---|
| Resultado e comentário dos pedidos de IA | 90 dias | 30–365 |
| Corpo de mensagens de conversas encerradas | desligado | 6–60 meses |
| Anonimizar contatos sem lead em andamento e sem atividade, mensagem ou reunião | desligado | 12–60 meses |

- Execução: `Privacy::RetentionScheduleJob` (cron, sem tenant) enfileira um `Privacy::RetentionJob < TenantJob`
  por organização ativa; sessões, por não terem organização, ficam no job de agendamento.
- A tela mostra uma **prévia** ("hoje, 37 contatos seriam anonimizados") antes de salvar; ligar a anonimização
  automática exige confirmar o aviso. Cada execução grava `privacy.retention_run` na auditoria com as contagens.
- Anonimização automática usa o mesmo `Privacy::AnonymizeSubject`, em lotes de 200.

### 4. Incidentes (`privacy_incidents`)

- Colunas: `title`, `detected_at`, `occurred_at`, `description`, `data_categories` (string[]: identificação,
  contato, comunicações, comercial, credenciais, outros), `affected_subjects` (estimativa), `risk_level` (`low`,
  `relevant`), `containment` (medidas), `status` (`open`, `contained`, `closed`), `anpd_notified_at`,
  `subjects_notified_at`, `notification_due_on` (3 dias úteis após `detected_at`, sem feriados), `closed_at`,
  `created_by_id`.
- Risco relevante mostra o prazo de comunicação em destaque até ANPD e titulares estarem marcados; risco baixo
  mostra "registro obrigatório, comunicação não exigida". Editar e fechar auditados.

### 5. Telas

- `/configuracoes/privacidade` vira página com abas (`Tabs` do sistema): **Solicitações** (padrão), **Incidentes**,
  **Retenção**, **Descadastros** (a lista de hoje, sem mudança). A aba fica na URL (`?aba=`).
- Solicitações: lista com filtros (situação, tipo, atrasadas) → "Nova solicitação" (formulário) → página
  `/configuracoes/privacidade/solicitacoes/:id` com os passos: identidade → localizar e marcar contatos → ação do
  tipo → resposta e conclusão.
- Ficha do contato: item "Solicitação LGPD" no menu de ações (com `privacy.manage`), que abre o formulário já com
  nome, e-mail e telefone.
- Tutoriais novos ou atualizados: privacidade (4 abas) e solicitação.

### Testes

- Request specs de solicitações, incidentes e retenção (permissão, isolamento, auditoria), alimentando a OpenAPI.
- Spec de serviço da anonimização que cria um titular com **tudo** (contato, consentimentos, 2 leads, atividades,
  reunião, conversa e mensagens, histórico, auditoria, pedido de IA, supressão) e depois procura o nome, e-mail e
  telefone em todas as colunas texto/jsonb de todas as tabelas da organização: zero ocorrências.
- **Teste crítico 9 (novo)**: titular anonimizado não recebe mensagem (cadência, resposta manual) nem depois de
  ser importado de novo, e os números do relatório do período não mudam.
- Retenção: cada regra com dado vencido e não vencido, e dado de outra organização intacto.
- Vitest das abas e da página da solicitação; E2E: solicitação de acesso (relatório baixado) → exclusão
  (contato anonimizado, reimportação bloqueada no envio) → incidente com prazo.

### Documentação

- `SECURITY.md` (itens LGPD como entregues, riscos atualizados), `BUSINESS_RULES.md` (seção Privacidade),
  `DATABASE.md`, `DECISIONS.md` (ADRs da anonimização, do HMAC da supressão e da retenção), `ROADMAP.md` (Sprint 7
  dividida, 7.1 entregue), `docs/INCIDENT_RESPONSE.md` (plano: papéis, triagem, contenção, prazos, comunicação às
  organizações e à ANPD, registro pós-incidente) e `docs/RETENTION.md` (tabela completa, inclusive backups).

## Decisões deixadas ao builder

- Nome exato das colunas de marcador e o texto "[removido]" (desde que seja um só, em uma constante).
- Formato visual do relatório HTML (segue o estilo das telas, imprimível).
- Como paginar a busca do localizador (limite razoável de 50 contatos por solicitação).
- Ordem das migrations e o backfill do `address_digest`.

## Limitações aceitas

- Nomes de contatos **excluídos antes** desta sprint continuam no `changeset` do `contact.deleted` da auditoria até
  o prazo de 5 anos. A partir de agora, `Crm::DestroyRecord` grava só o id do contato excluído (empresas e leads
  mantêm o nome).
- Cópias em backup do banco seguem o prazo de backup da infraestrutura (em `docs/RETENTION.md`).
