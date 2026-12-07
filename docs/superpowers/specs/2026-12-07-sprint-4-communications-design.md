# Sprint 4 — Comunicações: design

Data: 2026-12-07 · Situação: decisões do Claude (o usuário pediu para seguir com as escolhas dele)

## Intenção

O PRD aponta dois problemas que a Sprint 4 ataca: **cadências não param quando o lead responde** e o **tratamento de dados pessoais (LGPD) fica sem registro**. A sprint entrega a parte de comunicação da operação SDR sobre o CRM e a operação das Sprints 2 e 3:

- o SDR monta **cadências** (sequências de e-mail, WhatsApp, ligação e tarefa com esperas entre os passos);
- o gestor dispara **campanhas**, que aplicam uma cadência a uma lista de leads e mostram os resultados;
- os envios saem pelas **integrações** da organização (caixa de e-mail, WhatsApp Business pela API oficial);
- respostas chegam na **caixa de entrada** e **interrompem a cadência na hora**;
- **descadastro e consentimento por canal** bloqueiam qualquer envio, inclusive depois de reimportar o contato.

Fecha os testes críticos 3 (descadastro bloqueia comunicação), 4 (resposta interrompe sequência), 5 (webhook repetido não duplica) e 6 (falha de provedor tratada).

## Metas, não metas e o que seria fracasso

**Metas**
- Conectar uma caixa de e-mail (SMTP + IMAP) por pessoa ou da organização, e uma conta do WhatsApp Cloud API; um provedor **simulado** (sandbox) para desenvolvimento, demonstração e testes.
- Cadência com passos de e-mail, WhatsApp, ligação e tarefa; espera em dias/horas; janela de envio (dias e horário no fuso da organização); variáveis do contato.
- Campanha = cadência + leads; adicionar leads em lote pela lista (até 500, com prévia de quem entra e quem fica de fora e por quê); pausar, retomar, encerrar; resultados ao vivo.
- Motor de envio idempotente: nenhum passo executa duas vezes, nenhum e-mail sai em duplicidade, mesmo com job repetido ou dois processos ao mesmo tempo.
- Interrupção automática: resposta, reunião agendada, lead ganho ou perdido, descadastro, bounce.
- Caixa de entrada com as conversas por contato e canal; responder por e-mail (na mesma thread) e por WhatsApp (dentro da janela de 24 h, ou com modelo aprovado).
- Ligações: o passo de ligação vira tarefa do SDR com o número clicável e registro do resultado (atividade `call`).
- Lista de supressão por organização, descadastro em um clique (link e cabeçalho `List-Unsubscribe`), consentimento por canal no contato, palavras de saída no WhatsApp ("SAIR", "PARAR", "STOP").

**Não metas (ficam para depois)**
- OAuth do Gmail/Microsoft 365 (exige verificação do app no Google/Microsoft); a caixa conecta por SMTP + IMAP (senha de app).
- Telefonia integrada (discador, gravação, VoIP): a ligação continua feita pelo telefone do SDR.
- Rastreamento de abertura e clique (pixel e redirecionamento): pior para entregabilidade e para a LGPD; métricas usam envio, entrega, resposta, bounce e descadastro.
- Webhooks de saída para sistemas do cliente e API pública com token.
- Testes A/B, passos condicionais ("se abriu, então…"), editor de arrastar e soltar.
- Seções "por canal" e "por campanha" em `/relatorios`: os resultados ficam na tela da campanha nesta sprint.
- Respostas automáticas por IA (Sprint 5).

**Seria fracasso, mesmo funcionando**
- Mensagem enviada a quem se descadastrou, inclusive depois de o contato ser excluído e importado de novo.
- O lead responde e recebe o passo seguinte da cadência.
- Webhook ou e-mail lido duas vezes gerando duas mensagens, duas interrupções ou dois passos.
- Um provedor fora do ar derrubando a fila, perdendo mensagens ou mandando a mesma mensagem duas vezes ao voltar.
- SDR enxergando conversas de leads que não vê.
- Senha ou token de integração devolvido pela API ou gravado em log.
- Envio às 3h da manhã porque o horário foi calculado em UTC.

## Restrições (vindas do projeto)

- Toda tabela nova: `id: :uuid`, `organization_id NOT NULL`, índice único `(organization_id, id)`, índices começando por `organization_id`, FKs compostas para tabelas da organização, `acts_as_tenant`, migrations reversíveis.
- Nenhuma permissão nova; o catálogo já tem: `campaigns.read`, `campaigns.manage` (cadências e campanhas), `inbox.read`, `inbox.reply`, `integrations.manage`, `privacy.manage`, mais as de leads e contatos.
- Jobs que tocam dados da organização herdam `TenantJob`. Filas já existentes: `communications` (envios e passos), `webhooks` (eventos recebidos).
- Credenciais com Active Record Encryption (chaves por variável de ambiente; ambiente de desenvolvimento e teste ganham chaves fixas de exemplo).
- Serializers PORO, request specs alimentando a OpenAPI, auditoria para eventos sensíveis, histórico do lead para o que muda no lead.
- Frontend sem biblioteca nova (ADR-009): `src/components/ui`, markup copiado das telas vizinhas. Textos em pt-BR.
- Gem nova: `sidekiq-cron` (tarefas periódicas; o Sidekiq livre não tem). Nenhuma gem de HTTP: `Net::HTTP`; e-mail com `mail` e `net-imap`, que já vêm com o Rails.

## Abordagens consideradas (todas escolha do Claude)

| Decisão | Considerado | Escolhido | Por quê |
|---|---|---|---|
| Envio de e-mail | (a) caixa do SDR/organização por SMTP + IMAP; (b) provedor transacional (Postmark, SendGrid, SES) com webhooks; (c) OAuth Gmail/Outlook | **(a)** | Prospecção fria é proibida pelos termos dos provedores transacionais; é pela caixa do próprio SDR que as ferramentas de cadência enviam. (c) exige verificação do app no Google/Microsoft e entra depois, reaproveitando o mesmo adaptador. |
| WhatsApp | (a) Cloud API oficial da Meta; (b) BSP (Twilio, Gupshup) | **(a)** | O roteiro pede a API oficial; sem intermediário nem custo extra por mensagem. |
| Outbox transacional | (a) a própria tabela `messages` como outbox, gravada na transação do passo, com job após o commit e varredura a cada minuto; (b) tabela genérica `outbox_events` | **(a)** | O que precisa sair é sempre uma mensagem; uma tabela a menos e o estado do envio fica num só lugar. A varredura garante a entrega se o job se perder (Redis fora, processo morto). |
| Motor da cadência | (a) inscrição com `next_run_at` + varredura por minuto (`FOR UPDATE SKIP LOCKED`); (b) um job agendado por passo (`perform_in`) | **(a)** | Pausar, retomar, interromper e mudar a janela não precisam cancelar jobs no Redis; o banco é a fonte da verdade. Primeiro passo imediato também ganha um job direto para não esperar a varredura. |
| Campanha × cadência | (a) cadência é o modelo reutilizável, campanha aplica a cadência a leads; (b) inscrição direta na cadência sem campanha | **(a)** | Uma porta de entrada só; resultados sempre têm onde aparecer. "Adicionar à campanha" também existe na ficha do lead. |
| Ligações | (a) passo vira tarefa com número clicável e registro do resultado; (b) telefonia integrada | **(a)** | Telefonia é integração futura (o próprio menu de Integrações diz isso). |

## Design

### 1. Integrações (`channel_accounts`)

Tabela `channel_accounts`:
- `channel` (`email`, `whatsapp`), `provider` (`smtp_imap`, `whatsapp_cloud`, `sandbox`), `name`, `user_id` (opcional: caixa pessoal de um SDR), `default` (bool; uma padrão por canal na organização), `status` (`active`, `error`, `disabled`), `status_message`, `daily_limit` (e-mail; padrão 200), `settings` (jsonb, não sensível: host, porta, usuário, endereço do remetente, `phone_number_id`, `waba_id`, número exibido), `credentials` (texto criptografado com JSON: senha SMTP/IMAP, `access_token`, `app_secret`), `webhook_token` (aleatório, único, identifica a conta na URL do webhook), `verify_token` (WhatsApp), `imap_last_uid`, `last_checked_at`, timestamps.
- Uma caixa por pessoa (`user_id` único por canal quando presente).

Regras:
- Tudo exige `integrations.manage`. A API **nunca devolve credenciais**: devolve `has_credentials` e os campos de `settings`. Editar sem mandar a senha mantém a atual.
- "Testar conexão": SMTP (handshake e login), IMAP (login e `SELECT INBOX`), WhatsApp (`GET /{phone_number_id}`); o resultado vai para `status`/`status_message`. Criar e alterar contas e testar vão para a auditoria (sem credenciais).
- Remetente de um passo de e-mail: a caixa ativa do **dono do lead**; sem ela, a caixa padrão da organização. WhatsApp: a conta padrão. Sem conta ativa, o passo é **pulado** com o motivo `no_channel_account`.
- Conta em `error` (credencial recusada) não envia: as mensagens ficam na fila e saem quando a conta volta a `active` (testar conexão com sucesso).
- **Sandbox**: e-mail entregue pelo SMTP da aplicação (Mailpit em desenvolvimento, `ActionMailer` de teste nos specs); WhatsApp só registrado. Na conversa, contas sandbox mostram "Simular resposta", "Simular entrega" e "Simular falha" (rota só para contas sandbox).

Telas: `/integracoes` com cartões por conta (canal, situação, pessoa, limite diário, último teste), diálogos de e-mail (SMTP + IMAP) e de WhatsApp (mostra a URL do webhook e o token de verificação para colar no painel da Meta), sandbox em um clique.

### 2. Consentimento e supressão

Tabelas:
- `contact_consents`: `contact_id`, `channel` (`email`, `whatsapp`, `phone`), `status` (`opted_in`, `opted_out`), `source` (texto: "formulário do site", "pediu por telefone", "link de descadastro"…), `recorded_at`, `recorded_by_id`. Única por `(contact_id, channel)`; mudanças ficam no histórico do contato.
- `suppressions`: `channel`, `address` (e-mail em minúsculas ou telefone em E.164), `reason` (`unsubscribed`, `bounced`, `complained`, `manual`, `whatsapp_opt_out`), `source_message_id`, `created_by_id`, `notes`. Única por `(organization_id, channel, address)`. **Vale pelo endereço, não pelo contato**: excluir e importar o contato de novo não libera o envio.
- `contacts.phone_e164` (normalizado do `phone`, com 55 como país padrão), indexado, para casar mensagens de WhatsApp recebidas.

Elegibilidade (`Communications::Eligibility`), verificada **ao enfileirar e de novo imediatamente antes de entregar**:
- E-mail: contato com e-mail, endereço fora da supressão, consentimento de e-mail diferente de `opted_out`. Qualquer base legal serve (legítimo interesse cobre prospecção B2B; a supressão cobre quem pediu para sair).
- WhatsApp: telefone válido, fora da supressão e consentimento de WhatsApp **`opted_in`** (exigência da política da Meta para mensagens iniciadas pela empresa).
- Ligação: telefone presente e fora da supressão (`phone`).

Descadastro:
- Todo e-mail de cadência leva rodapé com link de descadastro e os cabeçalhos `List-Unsubscribe` e `List-Unsubscribe-Post: List-Unsubscribe=One-Click` (RFC 8058). O token é assinado (`MessageVerifier` por organização e mensagem), sem expiração.
- `POST /api/v1/unsubscribe/:token` (público, sem sessão): grava supressão + consentimento `opted_out` + interrompe as inscrições do contato (`opted_out`). Idempotente. Página pública `/descadastro/:token` no SPA confirma com um botão (evita descadastro por pré-visualização de antivírus) e chama a mesma rota.
- WhatsApp recebido com "SAIR", "PARAR", "STOP", "CANCELAR" ou "DESCADASTRAR" (mensagem inteira, sem diferenciar maiúsculas/acentos): supressão `whatsapp_opt_out`, consentimento `opted_out` e resposta automática de confirmação dentro da janela de 24 h.
- Bounce permanente (DSN 5.x.x lido pelo IMAP): supressão `bounced` do e-mail.

Permissões:
- Ver e alterar consentimento no contato: quem edita o contato (`contacts.manage` e visibilidade).
- Tela `/configuracoes/privacidade` (`privacy.manage`): lista e busca de supressões, incluir à mão (com nota), remover (exige motivo; vai para a auditoria). Incluir e remover supressão são auditados.

### 3. Mensagens e conversas (outbox)

`conversations`: `contact_id`, `lead_id` (lead em andamento do contato quando a conversa nasce; atualizado se o contato ganhar outro), `channel`, `channel_account_id`, `status` (`open`, `closed`), `last_message_at`, `last_inbound_at` (janela de 24 h do WhatsApp), `unread_count`, `subject`. Única por `(contact_id, channel, channel_account_id)` — uma thread por contato, canal e conta.

`messages`: `conversation_id`, `direction` (`outbound`, `inbound`), `channel`, `channel_account_id`, `contact_id`, `lead_id`, `step_run_id` (opcional), `sent_by_id` (pessoa que respondeu pela caixa de entrada; nulo nos automáticos), `status` (`queued`, `sending`, `sent`, `delivered`, `read`, `failed`, `bounced`, `canceled`, `received`), `idempotency_key` (único por organização), `provider_message_id` (único por conta), `email_message_id` (cabeçalho `Message-ID`, para casar respostas), `in_reply_to`, `subject`, `body` (texto), `template_name`/`template_params` (WhatsApp), `to_address`, `from_address`, `attempts`, `next_attempt_at`, `error_code`, `error_message`, `sent_at`, `delivered_at`, `read_at`, `received_at`.

Envio (`Messages::Deliver`, job `DeliverMessageJob` na fila `communications`):
1. Mensagem nasce `queued` **na mesma transação** que o passo da cadência ou a resposta na caixa de entrada; `after_commit` enfileira o job.
2. O job **reivindica** a mensagem com `UPDATE … SET status = 'sending' WHERE id = ? AND status = 'queued'` — se não atualizou nada, outro processo já pegou: sai sem fazer nada.
3. Revalida a elegibilidade e, para mensagens de cadência, se a inscrição ainda está ativa (com a linha da inscrição travada). Se não: `canceled` com o motivo.
4. Chama o adaptador do provedor com a `idempotency_key` (Message-ID determinístico no e-mail; o WhatsApp não tem chave de idempotência, então a reivindicação do passo 2 é a garantia).
5. Resultado:
   - sucesso → `sent`, `provider_message_id`, `sent_at`;
   - **falha temporária** (timeout, conexão, 5xx, 429) → volta para `queued` com `next_attempt_at` em 1, 5, 15, 60 e 180 min; na 6ª falha, `failed`;
   - **falha permanente** (endereço inválido, número sem WhatsApp, modelo inexistente) → `failed` com o código do provedor;
   - **credencial recusada** (401/535) → conta em `error`, mensagem de volta a `queued` sem contar tentativa.
6. `Communications::SweepJob` (a cada minuto, via sidekiq-cron): reenfileira `queued` com `next_attempt_at` vencido e de conta ativa, e devolve para `queued` as `sending` presas há mais de 10 min (processo morreu no meio — aceita-se o risco raro de duplicar nesse caso, documentado).
7. Limite diário da caixa: passou de `daily_limit` envios no dia (fuso da organização), a mensagem espera o próximo dia.

Recebimento:
- **E-mail**: `Communications::ImapPollJob` (a cada minuto, uma por conta `smtp_imap` ativa) lê as mensagens com UID maior que `imap_last_uid`. Casa a resposta por `In-Reply-To`/`References` com um `email_message_id` nosso; sem isso, pelo remetente com um contato da organização. Sem casar, ignora (não é conversa de prospecção). Deduplica pelo `Message-ID` recebido (único por conta). DSN de bounce: marca a mensagem original como `bounced` e cria a supressão quando permanente.
- **WhatsApp**: webhook (seção 4) → status (`sent`, `delivered`, `read`, `failed`) atualiza a mensagem pelo `provider_message_id`; mensagem recebida cria `received` casando o telefone com `contacts.phone_e164`. Status nunca "volta" (lido não vira entregue se os eventos chegarem fora de ordem).
- Toda mensagem recebida: atualiza a conversa (`open`, `unread_count`, `last_inbound_at`), a "última atividade" do lead, e **interrompe as inscrições ativas do contato com o motivo `replied`**.

### 4. Webhooks recebidos

`webhook_events`: `channel_account_id`, `provider`, `external_id`, `event_type`, `payload` (jsonb), `status` (`pending`, `processed`, `failed`, `ignored`), `attempts`, `error_message`, `received_at`, `processed_at`. **Único por `(channel_account_id, external_id)`.**

- `GET /webhooks/whatsapp/:webhook_token`: verificação da Meta (`hub.mode`, `hub.verify_token`, `hub.challenge`).
- `POST /webhooks/whatsapp/:webhook_token`: valida `X-Hub-Signature-256` (HMAC-SHA256 do corpo com o `app_secret`, comparação em tempo constante); assinatura inválida → 401 e nada gravado. Quebra o payload em eventos (cada status e cada mensagem), grava com `INSERT … ON CONFLICT DO NOTHING` pelo `external_id` (`wamid` + status, ou `wamid` da mensagem recebida) e responde 200 rápido. Cada evento novo enfileira `ProcessWebhookEventJob` (fila `webhooks`); a varredura reprocessa os `pending` antigos.
- Organização resolvida pela conta do token (fora do escopo de tenant só na busca da conta). Conta desativada → 200 sem processar (a Meta para de reenviar).
- Processar é idempotente por construção: o evento só passa de `pending` para `processed` uma vez (mesma reivindicação por `UPDATE` condicional).
- Rotas fora de `/api/v1`, sem sessão e com `rate_limit`.

### 5. Cadências

`cadences`: `name`, `description`, `status` (`draft`, `active`, `archived`), `send_days` (array de 0–6; padrão seg–sex), `send_start_minute`/`send_end_minute` (padrão 9:00–18:00, fuso da organização), `stop_on_meeting` (padrão verdadeiro), `created_by_id`, timestamps.

`cadence_steps`: `cadence_id`, `position`, `kind` (`email`, `whatsapp`, `call`, `task`), `wait_minutes` (espera desde o passo anterior; o primeiro pode ser 0), `subject`, `body` (e-mail e tarefa/ligação: instruções), `template_name`, `template_language`, `template_params` (WhatsApp: lista de textos com variáveis), `reply_in_thread` (e-mail: manda como resposta ao e-mail anterior da cadência). Única por `(cadence_id, position)`.

- Criar, editar, ativar e arquivar exige `campaigns.manage`; ver, `campaigns.read`.
- Cadência usada por campanha que já começou **não muda os passos** (inscrições em andamento ficariam inconsistentes): a tela oferece "Duplicar" para criar outra versão. Nome, descrição e janela podem mudar.
- Variáveis: `{{contato.nome}}`, `{{contato.primeiro_nome}}`, `{{contato.cargo}}`, `{{empresa.nome}}`, `{{remetente.nome}}`, `{{remetente.assinatura}}`, com valor padrão opcional (`{{contato.primeiro_nome|tudo bem}}`). Variável desconhecida é erro ao salvar. Pré-visualização com um lead escolhido.
- E-mail sai em texto simples (com versão HTML gerada das quebras de linha), rodapé de descadastro sempre acrescentado; sem imagens de rastreamento.
- WhatsApp em cadência usa **sempre modelo aprovado** (a empresa inicia a conversa). Os modelos vêm da conta (`GET /{waba_id}/message_templates`, botão "Sincronizar modelos"; guardados em `settings.templates`).

### 6. Campanhas e inscrições

`campaigns`: `name`, `description`, `cadence_id`, `status` (`draft`, `running`, `paused`, `finished`), `owner_id`, `started_at`, `finished_at`, timestamps.

`cadence_enrollments`: `campaign_id`, `cadence_id`, `lead_id`, `contact_id`, `status` (`active`, `paused`, `completed`, `stopped`), `stop_reason` (`replied`, `meeting_booked`, `lead_closed`, `opted_out`, `bounced`, `manual`, `campaign_finished`, `contact_missing`), `current_position` (último passo executado), `next_run_at`, `enrolled_by_id`, `stopped_by_id`, `stopped_at`, `completed_at`, timestamps. **Uma inscrição ativa ou pausada por lead** (índice único parcial), em qualquer campanha: ninguém recebe duas cadências ao mesmo tempo.

`cadence_step_runs`: `enrollment_id`, `step_id`, `status` (`done`, `skipped`, `failed`, `waiting`), `skip_reason`, `message_id`, `activity_id`, `ran_at`. **Único por `(enrollment_id, step_id)`**: o passo nunca executa duas vezes.

Regras:
- Criar e mexer em campanha exige `campaigns.manage`; ver, `campaigns.read`. Adicionar leads exige também ver os leads (escopo do `LeadPolicy`).
- Adicionar leads: até 500 por vez, da seleção da lista de leads (ação em lote "Adicionar à campanha", como a distribuição) ou da ficha do lead. **Prévia** antes de confirmar: quantos entram e quantos ficam de fora por motivo (já em outra cadência, lead ganho/perdido, sem contato, sem nenhum canal elegível no primeiro passo). Pensada para 50–200 leads (contagens por motivo, listas recolhidas).
- Inscrição em campanha `running` começa com `next_run_at` = agora (ajustado à janela); em `draft`, ao iniciar a campanha.
- Pausar campanha pausa todas as inscrições ativas; retomar recalcula `next_run_at` (nunca dispara atrasados em rajada: o passo vencido sai no próximo horário da janela). Encerrar para tudo com `campaign_finished`.
- Por lead (na campanha e na ficha): pausar, retomar, encerrar (`manual`).

Motor (`Cadences::Tick`, a cada minuto, e `RunEnrollmentJob` direto quando o primeiro passo é imediato):
1. Seleciona inscrições `active` de campanhas `running` com `next_run_at <= agora`, em lotes de 200, `FOR UPDATE SKIP LOCKED`, e enfileira `RunEnrollmentJob` para cada uma.
2. O job trava a inscrição, confere status e horário, pega o próximo passo e grava o `cadence_step_run` (o índice único impede a repetição; conflito = já executado, sai).
3. Fora da janela de envio (e-mail e WhatsApp), não executa: move `next_run_at` para a próxima abertura. Ligação e tarefa são criadas a qualquer hora (com prazo na próxima abertura).
4. Por tipo:
   - **e-mail/WhatsApp**: elegível → cria a `message` `queued` (mesma transação); não elegível → passo `skipped` com o motivo e segue;
   - **ligação/tarefa**: cria a atividade `task` (ligação: assunto "Ligar para …", corpo com instruções e o número) para o dono do lead, com prazo; o passo fica `waiting` e **a cadência espera a tarefa ser concluída** (concluir a tarefa agenda o próximo passo a partir daquele momento). Sem dono do lead, a tarefa fica sem responsável e aparece para quem vê o lead.
5. Agenda `next_run_at` = agora + `wait_minutes` do próximo passo (ajustado à janela). Sem próximo passo: `completed`.

Interrupções (`Cadences::Interrupt`), sempre com a linha da inscrição travada:
- mensagem recebida do contato em qualquer canal → `replied`;
- reunião criada para o lead (se `stop_on_meeting`) → `meeting_booked`;
- lead movido para etapa convertida ou descartada (de qualquer jeito: ficha, quadro, importação) → `lead_closed`;
- descadastro em qualquer canal → `opted_out`;
- bounce permanente → `bounced`;
- lead excluído → inscrição apagada junto (cascade).
- A mensagem já `queued` de uma inscrição interrompida é cancelada na entrega (passo 3 do envio). Corrida resposta × envio: o envio trava a inscrição antes de chamar o provedor; se a resposta chegou antes, a mensagem é cancelada.
- Cada inscrição, interrupção e conclusão vai para o **histórico do lead** (`cadence_enrolled`, `cadence_stopped` com o motivo, `cadence_completed`).

Resultados da campanha (ao vivo, `Campaigns::Stats`): inscritos; por situação; interrompidos por motivo; mensagens por canal (enviadas, entregues, falhas, bounces); **responderam** (inscrições `replied`) e taxa de resposta sobre quem recebeu algo; reuniões agendadas e leads convertidos depois da inscrição; descadastros.

Telas:
- `/cadencias`: lista (nome, passos, situação, campanhas que usam). `/cadencias/:id`: editor em linha do tempo vertical — cada passo é um cartão com "Dia N", ícone do canal e o conteúdo; adicionar entre passos, mover para cima/baixo, editar em diálogo, janela de envio, pré-visualizar com um lead.
- `/campanhas`: lista com situação, inscritos, taxa de resposta. `/campanhas/:id`: cartões de resultados, ações (iniciar, pausar, retomar, encerrar) e lista das inscrições com filtro por situação e ações por lead.
- Ficha do lead: bloco "Cadência" (campanha atual, próximo passo e quando, pausar/encerrar, adicionar a uma campanha) e bloco "Conversas" (mensagens do contato, com situação de cada envio).

### 7. Caixa de entrada

- `GET /conversations` com filtros: minhas (lead de que sou dono) ou todas, canal, abertas/fechadas, não lidas. **Visibilidade = a do lead** (`LeadPolicy::Scope`); conversa sem lead só para quem tem `leads.read_all`. Exige `inbox.read`.
- Abrir a conversa zera `unread_count`. Fechar/reabrir exige `inbox.reply`.
- Responder exige `inbox.reply` e poder editar o lead: e-mail sai pela mesma conta, como resposta (`In-Reply-To`/`References`, assunto com "Re:"), com rodapé de descadastro; WhatsApp em texto livre só até 24 h depois da última mensagem recebida, depois disso só com modelo. A mesma elegibilidade vale (descadastrado não recebe nem resposta manual).
- Tela `/caixa-de-entrada`: duas colunas (lista de conversas com nome, canal, trecho e horário, não lidas em destaque; thread com as mensagens e a caixa de resposta); no celular, uma coluna por vez. Contador de não lidas no menu.

### 8. Ligações

- Passo de ligação: tarefa com o número (`tel:`), o roteiro do passo e um botão "Registrar ligação" que abre o diálogo com resultado (atendeu, não atendeu, caixa postal, número errado, pediu para não ligar) e anotações; grava a atividade `call` (conta nos indicadores `activities` e `calls` da Sprint 3) e conclui a tarefa.
- "Pediu para não ligar" grava a supressão do telefone (`phone`, `unsubscribed`) e interrompe a cadência (`opted_out`).
- O mesmo diálogo fica disponível na ficha do lead fora da cadência (hoje só há a atividade genérica).

### Testes

- Testes críticos como specs nomeados:
  - **3**: descadastro pelo link → nenhum passo seguinte envia; contato excluído e reimportado continua bloqueado; resposta manual também bloqueada.
  - **4**: e-mail recebido em resposta (IMAP simulado) e WhatsApp recebido interrompem a inscrição; corrida: resposta chega entre a criação da mensagem e a entrega → mensagem cancelada.
  - **5**: o mesmo POST de webhook duas vezes (e o mesmo e-mail lido duas vezes) → um evento, uma mensagem, uma interrupção; job de passo executado duas vezes → um `step_run`, uma mensagem; dois `DeliverMessageJob` para a mesma mensagem → uma entrega.
  - **6**: falha temporária re-tenta com espera crescente e, na última, fica `failed`; permanente falha sem nova tentativa e a cadência segue; credencial recusada põe a conta em `error` e segura a fila até reconectar.
- Isolamento (teste crítico 1) para todas as rotas novas e para o webhook (token de uma conta não grava em outra organização); permissões (teste crítico 2).
- Janela de envio no fuso (`America/Sao_Paulo`): passo vencido às 20h de sexta sai às 9h de segunda.
- Adaptadores testados com um servidor HTTP falso (`Net::HTTP` contra um stub), sem chamadas reais. Assinatura do webhook com o algoritmo documentado da Meta.
- Vitest nas telas novas. E2E: integração sandbox → cadência (e-mail imediato + WhatsApp em 2 dias) → campanha com leads da lista → e-mail chega no Mailpit → "Simular resposta" → inscrição interrompida e conversa na caixa de entrada → descadastro pelo link do e-mail → lead seguinte bloqueado.

### Documentação

ROADMAP (Sprint 4 entregue, testes críticos 3–6), BUSINESS_RULES (integrações, consentimento e supressão, cadências, campanhas, caixa de entrada, ligações), DATABASE, API (inclui webhooks e descadastro público), DECISIONS (ADRs: caixa por SMTP+IMAP, outbox em `messages`, motor por varredura, campanha × cadência, consentimento por canal e supressão por endereço), SECURITY (credenciais criptografadas, assinatura de webhook, rotas públicas), ARCHITECTURE (adaptadores e jobs periódicos), README (variáveis de ambiente e sidekiq-cron).

## Decisões deixadas ao builder

- Nomes de classes, divisão em arquivos e formato exato dos JSON (seguindo `docs/API.md`).
- Detalhes do parser de DSN (o mínimo: `multipart/report` com `Status: 5.x.x` e o `Original-Message-ID`/`Message-ID` citado).
- Índices extras depois de olhar o `EXPLAIN` da varredura e da lista de conversas com alguns milhares de linhas.
- Quantos itens a varredura processa por minuto (começar com 200 inscrições e 500 mensagens) e se o IMAP lê no máximo 100 mensagens por conta por rodada.
