# Roteiro

| Sprint | Escopo | Situação |
|---|---|---|
| 1 — Foundation | Rails, React, Docker, PostgreSQL, Redis, autenticação, organizações, memberships, permissões, layout, testes de isolamento | **Concluída** (ver abaixo) |
| 2 — CRM | Empresas, contatos, leads, importação CSV/XLSX, pipeline configurável, histórico, atividades, tags, exportação, OpenAPI | **Concluída** (ver abaixo) |
| 3 — SDR Operations | Equipes, distribuição manual/automática, metas, produtividade, dashboard com filtros, reuniões | **Concluída** (ver abaixo) |
| 4 — Communications | Campanhas, cadências (motor Sidekiq com idempotência, horários, interrupções), e-mail, WhatsApp Cloud API, ligações, webhooks, caixa de entrada, supressão/consentimento, Transactional Outbox | **Concluída** (ver abaixo) |
| 5 — AI Intelligence | Copilot (resumo, e-mail, qualificação, próxima ação, análise, insights, preparação de reunião), uso/limites, feedback | **Concluída** (ver abaixo) |
| 6 — Tutoriais | Tutorial em passos em cada tela do app, aberto pelo "?" no topo | **Concluída** (ver abaixo) |
| 7 — Production Ready | 7.1 LGPD (titulares, retenção, incidentes) · 7.2 RLS, monitoramento, desempenho, arquivos em S3 · 7.3 planos e limites · 7.4 operação e guia do piloto | **Concluída**, sem cobrança automática (ver abaixo) |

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

## Sprint 4 — entregue

- Integrações (`/integracoes`): caixas de e-mail SMTP + IMAP (também uma por pessoa), WhatsApp Cloud API (URL do webhook e token de verificação para o painel da Meta) e provedor **sandbox** para testar sem enviar de verdade. Testar conexão, sincronizar modelos do WhatsApp, credenciais criptografadas e nunca devolvidas pela API.
- Consentimento por canal na ficha do contato e lista de supressão por endereço (`/configuracoes/privacidade`): descadastro pelo link do e-mail (página pública `/descadastro/:token` e um clique pelo cabeçalho `List-Unsubscribe-Post`), "SAIR" no WhatsApp, bounce permanente, inclusão manual e "pediu para não ligar".
- Outbox de mensagens: toda mensagem nasce na fila na mesma transação de quem a pediu, é reivindicada uma única vez, revalidada antes de sair e re-tentada com espera crescente; credencial recusada põe a conta em erro e segura a fila até reconectar.
- Webhooks do WhatsApp com assinatura validada e eventos únicos por conta; leitura de respostas e bounces por IMAP a cada minuto.
- Cadências (`/cadencias`): editor em linha do tempo com e-mail, WhatsApp (modelo aprovado), ligação e tarefa, esperas em dias e horas, janela de envio no fuso da organização, variáveis, pré-visualização com um lead e "Duplicar" quando a cadência já está em uso.
- Campanhas (`/campanhas`): leads entram pela seleção em lote da lista de leads (com prévia de quem fica de fora e por quê), resultados ao vivo (contatados, taxa de resposta, reuniões, convertidos, descadastros, mensagens por canal, interrupções) e ações por campanha e por lead.
- Motor de cadência por varredura a cada minuto: um passo nunca executa duas vezes; a cadência para sozinha com resposta, reunião, lead ganho/perdido, descadastro ou bounce.
- Caixa de entrada (`/caixa-de-entrada`): conversas de e-mail e WhatsApp com a visibilidade do lead, não lidas em destaque e no menu, resposta no mesmo fio, WhatsApp fora da janela de 24 h só por modelo, simulação no sandbox.
- Ligações: "Registrar ligação" na ficha do lead e na tarefa do passo de ligação (no painel, com o número clicável); conta nos indicadores da Sprint 3.
- Ficha do lead com os blocos Cadência e Conversas.
- Seeds com contas sandbox, 2 cadências, 2 campanhas com 80 inscrições em situações variadas, conversas e supressões.
- E2E do fluxo: integração sandbox → cadência → campanha com leads da lista → e-mail no Mailpit → "Simular resposta" → inscrição interrompida e conversa na caixa de entrada → descadastro pelo link → novo lead do mesmo contato bloqueado.

Limitações conhecidas: a caixa de entrada atualiza a cada 30 s (sem push); um único remetente de WhatsApp por organização (a conta padrão); e-mail só em texto simples, sem anexos; sem rastreamento de abertura; a varredura processa até 2.000 passos por minuto; uma mensagem presa em "enviando" por mais de 10 minutos (processo morreu no meio) volta para a fila e, raramente, pode sair duas vezes.

## Sprint 5 — entregue

- Ativação por organização (`/configuracoes/ia`, `organization.manage`): ligar exige aceitar o aviso de dados (provedor Anthropic, EUA; o que vai e o que não vai); limite mensal de créditos (teto do plano) e de pedidos por pessoa por dia; ligar, desligar e mudar limite são auditados.
- Oito recursos, sempre como sugestão revisada por uma pessoa: resumo do lead, próxima ação, qualificação (BANT) e cartão Copilot na ficha; análise da conversa e sugestão de resposta (com tom) na caixa de entrada; rascunho de e-mail do passo de cadência; preparação de reunião; insights da equipe em `/copilot`.
- A IA não muda nada: cada sugestão vira, no máximo, um formulário já preenchido (ligação, tarefa, reunião, mudança de etapa, descarte, resposta) que a pessoa confere e salva pelas rotas e permissões de sempre. "Usado" e 👍/👎 só ficam registrados no pedido.
- Pedidos assíncronos (fila `ai`) com acompanhamento na tela, reaproveitamento de resultado igual por 24 h sem custo, reserva do custo estimado ao pedir e varredura de pedidos presos a cada minuto.
- Contexto mínimo por recurso: sem e-mail, telefone, LinkedIn nem CPF/CNPJ (inclusive no meio dos textos); pessoas dos insights vão como P1…Pn; dados do CRM vão delimitados como dados, nunca como instrução.
- Consumo em `/copilot` (por recurso, com taxa de útil e de uso, e por pessoa) e histórico dos pedidos; quem não vê a equipe vê só o próprio consumo e o limite diário.
- Provedor `sandbox` determinístico (desenvolvimento, testes, E2E e seeds); adaptador Anthropic com saída estruturada, `effort` por recurso e falhas classificadas (indisponível, recusa, saída inválida, chave ausente).
- Seeds com a IA ligada e 150 pedidos dos últimos 30 dias, de 14 pessoas e dos 8 recursos, com feedback e uso em parte deles.
- E2E (uma pessoa, para a suíte caber no limite de cadastros por IP): liga a IA (sem aceite não salva) → resumo e próxima ação na ficha, 👍 e o registro de ligação sugerido aberto → na caixa de entrada analisa, pede a resposta, usa e envia → prepara a reunião → gera insights → consumo por recurso e por pessoa em `/configuracoes/ia`. Os papéis (SDR, executivo, leitor, gestor) ficam nos specs de request e no Vitest.

Limitações conhecidas: sem streaming (o resultado aparece inteiro quando fica pronto, com consulta a cada 1,5 s); resultados são por pessoa (um colega não vê o resumo que outro gerou); os preços por modelo ficam em `config/ai.yml` e precisam acompanhar a tabela do provedor.

## Sprint 6 — entregue

- Botão "?" no topo de todas as telas do app logado (ao lado do menu da conta): abre o tutorial da tela aberta.
- Tutorial em passos (3 a 5 por tela): bolinhas de progresso, título do passo, cartões com ícone, palavras-chave e texto de apoio; "Anterior · N/T · Próximo", "Concluir" no último, setas do teclado; reabrir volta ao primeiro passo.
- 27 telas cobertas: dashboard, leads (lista e ficha), contatos e empresas (lista e ficha), importar e exportar (lista, nova importação e importação), equipe, reuniões, relatórios, caixa de entrada, campanhas (lista e detalhe), cadências (lista e editor), integrações, AI Copilot e as 7 páginas de configurações.
- Conteúdo num arquivo só (`frontend/src/features/tutorials/content.ts`), uma entrada por rota; um teste garante que toda tela do menu, das configurações e de detalhe tem tutorial.
- Sem backend: nada é gravado (o tutorial não abre sozinho nem guarda quem já viu).

## Sprint 7 — entregue

**7.1 LGPD** (`/configuracoes/privacidade`)
- Solicitações de titulares com prazo de 15 dias: identidade → localizar contatos → relatório de acesso, anonimização ou bloqueio → resposta. Também pelo botão "Solicitação LGPD" na ficha do contato.
- Anonimização em todas as tabelas, mantendo os números, e bloqueio do endereço por resumo: nem reimportada a pessoa volta a receber mensagem.
- Retenção diária com prazos fixos e três configuráveis, com prévia; registro de incidentes com o prazo legal; plano de resposta da plataforma.

**7.2 Endurecimento**
- Row Level Security no PostgreSQL, com a suíte inteira rodando sob o papel restrito no CI.
- `GET /health/metrics` com alertas, erros em log estruturado, arquivos em S3 ou compatível.
- Medição com 50 mil leads: rota mais lenta em 0,36 s. Nada precisou de otimização.
- Defeitos antigos corrigidos: `/health/ready` sempre respondia "ok"; o primeiro deploy abortava no seed; o nginx recusava planilhas acima de 1 MB; o contêiner do Sidekiq ficava "unhealthy"; um time na mesma rede era barrado no cadastro.

**7.3 Planos e limites** (`/configuracoes/plano`)
- Piloto, Starter, Growth, Business e Enterprise, com os seis limites do PRD e o uso de cada um. O limite só barra o que é novo.

**7.4 Operação e pilotos**
- [OPERATIONS.md](OPERATIONS.md) e [PILOT_GUIDE.md](PILOT_GUIDE.md).

Limitações conhecidas: sem cobrança, nota fiscal nem troca de plano pela tela; números dos limites a confirmar com o negócio; plano de incidentes sem revisão jurídica e sem nomes; prazo de incidente não desconta feriados; sem rotina para apagar uma organização inteira; sem serviço de erros; sem teste de carga com muitas pessoas ao mesmo tempo nem teste de invasão; integrações reais de e-mail, WhatsApp e IA ainda não testadas com contas de verdade.

## Testes críticos — cobertura

| # | Teste | Situação |
|---|---|---|
| 1 | Organização A não acessa dados da B | ✅ request, model, FK e E2E (inclui equipes, reuniões, metas, distribuição e indicadores) |
| 2 | Sem permissão não acessa | ✅ request + policies + E2E |
| 3 | Descadastramento bloqueia comunicação | ✅ `spec/requests/critical/communications_spec.rb` (link, contato excluído e reimportado, resposta manual) + E2E |
| 4 | Resposta interrompe sequência | ✅ e-mail por IMAP e WhatsApp por webhook; corrida resposta × entrega cancela a mensagem + E2E |
| 5 | Webhook repetido não duplica | ✅ webhook, e-mail lido duas vezes, passo executado duas vezes e entrega em dobro |
| 6 | Falha de provedor tratada | ✅ falha temporária com espera crescente, permanente sem nova tentativa, credencial recusada segura a fila |
| 7 | IA não executa ação não autorizada | ✅ `spec/requests/critical/ai_spec.rb` (os oito recursos com sugestões agressivas e mensagem com instruções não mudam o CRM; negação por permissão, IA desligada e limite) + isolamento |
| 8 | Job não roda com organização errada | ✅ `TenantJob` |
| 9 | Titular anonimizado não recebe mensagem, nem importado de novo, e os relatórios não mudam | ✅ `spec/requests/critical/privacy_spec.rb` + E2E |
