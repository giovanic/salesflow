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

## ADR-004 — acts_as_tenant com `require_tenant`; RLS na Sprint 7 (feito: ADR-035)

Contexto: a especificação pede RLS "quando aplicável". RLS exige um papel de banco sem privilégio de dono, `SET LOCAL` por transação (inclusive em jobs) e cuidado com pool de conexões.
Decisão: na Sprint 1, isolamento por aplicação em camadas (escopo automático que **falha** sem tenant, policies, FKs compostas, `TenantJob`) e testes. RLS entra na Sprint 7, quando o volume de tabelas de negócio justifica a complexidade e dá para medir o impacto.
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

## ADR-011 — Modelo do CRM e pipeline único por organização

Decisão: empresa, contato e lead são tabelas separadas; o lead é a oportunidade de prospecção e aponta para um contato e/ou uma empresa. Cada organização tem **um** pipeline, com etapas configuráveis de três tipos (em andamento, convertido, descartado). Um contato só pode ter um lead em andamento por vez.
Consequências: relatórios e quadro ficam simples. Pipelines múltiplos (por produto ou equipe) exigirão uma tabela `pipelines` e a coluna nas etapas; a migração é aditiva. **A confirmar com o produto.**

## ADR-012 — Histórico separado da auditoria

Decisão: `history_events` registra o que mudou em cada empresa, contato e lead, e qualquer pessoa que vê o registro vê o histórico. `audit_logs` continua restrito (`audit_logs.read`) e recebe só eventos sensíveis: exclusões, importações iniciadas, exportações pedidas e baixadas, alterações do pipeline.
Consequências: o histórico pode crescer com o volume de leads; retenção definida na Sprint 7.

## ADR-013 — Importação em etapas e linha a linha

Decisão: envio → mapeamento (sugestão automática pelo cabeçalho) → pré-visualização das 20 primeiras linhas numa transação desfeita (mesmo código da importação real) → início com trava de linha → `DataImportJob` na fila `imports`. Cada linha tem a própria transação; erros são guardados por linha (até 500). Deduplicação: empresa por CNPJ, domínio ou nome; contato por e-mail ou, sem e-mail, por nome na mesma empresa; lead pelo lead em andamento do mesmo contato (ou da empresa, quando não há contato). Limites: 10 MB e 50 mil linhas. CSV com detecção de separador e de codificação (UTF-8 ou Windows-1252, padrão do Excel no Brasil); XLSX pela gem `roo`. `Idempotency-Key` evita duplicar o envio.
Consequências: uma linha com erro não derruba as outras. Se o processo morrer no meio, a importação fica "processando"; retomada automática fica para quando houver monitoramento de jobs.

## ADR-014 — Exportação assíncrona e com prazo

Decisão: a exportação é um registro (`data_exports`) gerado pelo `DataExportJob` com os mesmos filtros e o mesmo escopo de permissão da listagem, revalidados no job. CSV em UTF-8 com BOM e `;` (abre direto no Excel em português). Células que começam com `=`, `+`, `-`, `@`, tab ou CR recebem `'` na frente (injeção de fórmula). O arquivo expira em 24 h (`DataExportPurgeJob` apaga) e só quem pediu baixa.
Consequências: nada de exportação síncrona grande travando o Puma; os dados pessoais não ficam disponíveis indefinidamente.

## ADR-015 — OpenAPI gerada dos request specs

Decisão: `rspec-openapi` escreve `backend/doc/openapi.yaml` a partir dos request specs (`OPENAPI=1`), servido em `GET /api/v1/openapi.yaml`. Specs de caminhos negativos ou de isolamento são marcados `openapi: false`. O CI regenera o arquivo e falha se ele mudar.
Consequências: a documentação não diverge da API testada. Descrições ricas dos campos ficam limitadas ao que os exemplos mostram.

## ADR-016 — Permissão `crm.configure` e novas gems

Decisão: configurar pipeline e tags exige `crm.configure` (administrador e gestor comercial; migration de dados adiciona às funções existentes). Gems novas: `roo` (XLSX), `csv` (saiu da biblioteca padrão no Ruby 3.4) e `rspec-openapi` (só teste). Active Storage (disco local em desenvolvimento) guarda os arquivos de importação e exportação.
Consequências: produção precisa de um serviço de armazenamento (S3 ou compatível) configurado antes do uso real (ADR-037).

## ADR-017 — Distribuição automática por rodízio com trava de linha

Decisão: a distribuição automática é um rodízio por equipe (a equipe padrão da organização), não um motor de regras. `Distribution::RoundRobin` trava a linha da equipe (`SELECT … FOR UPDATE`), lista os membros que recebem leads e estão ativos, em ordem fixa, escolhe o seguinte ao ponteiro `last_assigned_user_id` e grava o ponteiro na mesma transação do lead. A importação chama o rodízio linha a linha, cada uma na sua transação. A distribuição em lote usa o mesmo rodízio.
Consequências: justo e previsível com uma configuração simples; regras por critério (origem, segmento) podem vir por cima depois. A trava serializa só as atribuições da mesma equipe e dura pouco. Testado com duas threads simultâneas.

## ADR-018 — Indicadores calculados ao vivo

Decisão: relatórios, produtividade e progresso de metas são consultas agrupadas direto nas tabelas (atividades, reuniões, histórico, leads), no fuso da organização, sem totais pré-calculados. Conversões vêm de eventos imutáveis `stage_changed` (com `to_kind` e `owner_id` no metadata), não do estado atual do lead. O escopo (só os próprios números ou a equipe) é aplicado no servidor antes de qualquer filtro.
Consequências: os números sempre batem com as listas e nada precisa ser sincronizado. Se o volume pedir, totais diários por job entram na Sprint 7 (os índices atuais foram escolhidos pelo `EXPLAIN`).

## ADR-019 — Reunião como cadastro próprio e leitura do lead pelo executivo

Decisão: reunião é uma tabela própria (`meetings`) com ciclo de vida (agendada → realizada, não compareceu ou cancelada) e dois donos (quem agendou e o executivo), separada da atividade `meeting`, que continua como anotação. O `LeadPolicy` passa a deixar o executivo de uma reunião **ver** o lead dela (sem editar), enquanto a reunião for dele; a API indica isso com `can_edit`. Agendar não move a etapa do lead.
Consequências: a passagem SDR → executivo funciona sem dar ao executivo a carteira do SDR. Reatribuir a reunião tira o acesso do executivo anterior. Integração com calendário externo fica para depois.

## ADR-020 — Uma equipe por pessoa e metas com a composição atual

Decisão: `team_memberships` é único por pessoa na organização, para os totais por equipe não contarem ninguém duas vezes. Não guardamos o histórico de composição: progresso de meta de equipe e filtros por equipe usam quem está na equipe hoje, também para períodos passados. O gestor da equipe é informativo e não dá permissão.
Consequências: modelo e telas simples. Trocar alguém de equipe muda os números passados da equipe; está documentado como limitação.

## ADR-021 — Caixa de e-mail por SMTP + IMAP

Decisão: o e-mail de prospecção sai pela caixa da própria empresa (ou do SDR) por SMTP e as respostas são lidas por IMAP a cada minuto, em vez de um provedor transacional com webhooks. Respostas casam pelo `In-Reply-To`/`References` com o `Message-ID` que geramos (e, sem ele, pelo remetente); bounces chegam como DSN na mesma caixa. Na primeira leitura de uma caixa o ponteiro vai para o UID atual, sem processar o histórico.
Consequências: entregabilidade e reputação são as da caixa do cliente, sem contratar outro serviço; a leitura tem até um minuto de atraso. Gmail e Microsoft 365 exigem senha de app (OAuth fica para depois).

## ADR-022 — Outbox de mensagens na própria tabela `messages`

Decisão: a mensagem nasce `queued` na mesma transação do passo da cadência ou da resposta, e o `DeliverMessageJob` a reivindica com `UPDATE … WHERE status = 'queued'`. A elegibilidade (supressão, consentimento) e a situação da inscrição são verificadas de novo, com a inscrição travada, antes de chamar o provedor. Falha temporária re-tenta em 1, 5, 15, 60 e 180 minutos; permanente vira `failed`; credencial recusada põe a conta em erro e devolve a mensagem à fila. Uma varredura por minuto reenfileira o que ficou para trás.
Consequências: nenhuma mensagem se perde entre o banco e o Sidekiq e nenhuma sai duas vezes por jobs repetidos. Uma mensagem presa em `sending` por mais de 10 minutos volta à fila: se o processo morreu depois de entregar, pode sair de novo (risco aceito e documentado).

## ADR-023 — Motor de cadência por varredura

Decisão: um job por minuto (`Cadences::TickJob`) pega as inscrições vencidas em lotes com `FOR UPDATE SKIP LOCKED` e enfileira um `RunEnrollmentJob` por inscrição; o passo executado é gravado em `cadence_step_runs`, único por (inscrição, passo). Nada de jobs agendados para daqui a dias.
Consequências: pausar, retomar, mudar janela e interromper são só mudanças de linha, sem caçar jobs agendados no Redis; retomar nunca dispara atrasados em rajada. Precisão de um minuto e até 2.000 passos por minuto.

## ADR-024 — Campanha × cadência

Decisão: a cadência é o roteiro reutilizável (passos e janela); a campanha é a execução com um público e resultados. A inscrição liga lead, campanha e cadência; um lead só tem uma inscrição ativa ou pausada em todo o sistema. Cadência em uso por campanha iniciada não muda os passos ("Duplicar" cria outra versão).
Consequências: resultados comparáveis por campanha e nenhum lead recebendo duas sequências ao mesmo tempo. Trocar o texto de uma cadência em andamento exige duplicar e começar outra campanha.

## ADR-025 — Consentimento por canal e supressão por endereço

Decisão: o consentimento é do contato, por canal; a supressão é do **endereço** (e-mail ou telefone normalizado), por organização. E-mail de prospecção B2B usa a base legal do contato (legítimo interesse) com descadastro sempre disponível; WhatsApp exige `opted_in` (política da Meta). A verificação roda ao enfileirar e de novo antes de entregar.
Consequências: excluir e reimportar o contato não libera o envio; descadastrado não recebe nem resposta manual. Remover uma supressão é ação auditada que exige motivo.

## ADR-026 — Chave da plataforma e adaptador próprio para o LLM

Decisão: o SalesFlow chama a Anthropic com a chave da plataforma (`ANTHROPIC_API_KEY`), não com a de cada cliente. A chamada passa por `app/adapters/llm` (`Llm::Anthropic`, `Llm::Sandbox`, escolhidos pelo `Llm::Registry`), no mesmo padrão dos canais, com erros classificados (`Unavailable`, `Refused`, `InvalidOutput`, `Misconfigured`). A gem `anthropic` 2.18 expõe o fallback por recusa na API beta: o adaptador usa `fallbacks: :default` e grava o modelo que respondeu.
Consequências: a organização liga a IA sem configurar nada e o consumo é controlado por nós (créditos). Trocar de provedor ou de modelo é trocar o adaptador ou `AI_MODEL`. O sandbox determinístico deixa testes, E2E e seeds sem rede.

## ADR-027 — Pedidos de IA assíncronos

Decisão: todo pedido vira uma linha em `ai_requests` e roda em `Ai::RunRequestJob` (fila `ai`, `TenantJob`). O job reivindica o pedido com `UPDATE` condicional, remonta o contexto com o acesso **atual** da pessoa (quem perdeu o acesso no meio recebe `forbidden`) e só grava no próprio pedido. A tela consulta o pedido até ficar pronto. `Ai::SweepJob` (a cada minuto) transforma em falha o que ficou preso mais de 5 minutos e libera a reserva.
Consequências: requisições HTTP curtas e provedor lento não prende o Puma; o resultado fica registrado com custo e latência. Sem streaming: o texto aparece inteiro quando pronto.

## ADR-028 — Chamada única, sem ferramentas

Decisão: cada recurso faz uma chamada só, com o contexto montado pelo servidor e saída estruturada (JSON Schema do recurso, validado de novo localmente). A IA não tem ferramentas nem acesso a dados além do enviado, e o resultado é só uma sugestão: qualquer mudança no CRM passa pelas rotas e permissões de sempre, por ação da pessoa.
Consequências: injeção de prompt num e-mail recebido não consegue agir (teste crítico 7); o custo por pedido é previsível. Perguntas abertas sobre o CRM ("quais leads…") ficam fora do escopo.

## ADR-029 — Créditos pelo custo do provedor

Decisão: o limite é em créditos (1 crédito = US$ 0,01 de custo de tokens, pelos preços de `config/ai.yml`), não em número de pedidos. Ao pedir, o custo máximo estimado fica reservado (com a linha da organização travada); ao terminar, vale o custo real e a reserva some. O limite diário por pessoa conta pedidos.
Consequências: recursos caros (insights) pesam mais que rascunhos, e dois pedidos simultâneos não furam o limite. Os preços precisam acompanhar a tabela do provedor; modelo sem preço conhecido custa como o Opus.

## ADR-030 — Reaproveitamento por 24 horas

Decisão: um pedido igual (mesma pessoa, recurso, registro e mesmo prompt, pelo `input_digest`) a um pronto nas últimas 24 h devolve o resultado guardado, sem custo e sem contar no limite diário. "Gerar de novo" força uma nova chamada.
Consequências: abrir a ficha várias vezes não gasta créditos; qualquer mudança no registro muda o prompt e gera um resultado novo.

## ADR-031 — Exclusão a pedido do titular é anonimização

Decisão: atender a exclusão (LGPD, art. 18) apaga o dado pessoal em todas as tabelas e mantém os registros com marcador ("Titular removido #…", "[removido]"). É irreversível, exige identidade conferida e o nome digitado. A solicitação guarda quem pediu por 5 anos, como prova do atendimento.
Consequências: relatórios, metas e funil não mudam. Toda coluna nova com dado pessoal precisa entrar em `Privacy::AnonymizeSubject`; um teste varre todas as tabelas procurando o titular e falha se algo sobrar.

## ADR-032 — Bloqueio de contato por resumo do endereço

Decisão: cada supressão guarda também um HMAC-SHA256 do endereço, com chave por organização derivada da `SECRET_KEY_BASE`. Na anonimização o endereço some e só o resumo fica.
Consequências: a pessoa removida e importada de novo continua bloqueada, sem guardarmos o endereço dela. Trocar a `SECRET_KEY_BASE` invalida esses resumos: exige planejar a troca.

## ADR-033 — Retenção fixa para dado técnico, configurável para dado do cliente

Decisão: conteúdo de webhook, planilhas, sessões, convites e auditoria têm prazo fixo no código. Resultados da IA, texto de conversas encerradas e contatos parados têm prazo da organização; os dois últimos começam desligados, sempre com prévia do que seria atingido, e anonimizar contatos parados exige aceite.
Consequências: o padrão nunca apaga dado comercial. Prazos em [RETENTION.md](RETENTION.md).

## ADR-034 — Planos no código, sem cobrança automática

Decisão: o catálogo fica em `app/models/plan.rb`, com os nomes, os preços e os seis limites do PRD (pessoas, leads, campanhas, mensagens, integrações e IA). Organizações começam no plano Piloto. O limite só barra o que é novo e devolve `plan_limit_reached`; no limite de mensagens a cadência espera. Quem troca o plano é o time do SalesFlow (`plans:set`), com registro na auditoria.
Consequências: dá para operar pilotos já. Cobrança, nota fiscal e troca pela tela dependem de escolher um meio de pagamento. **Os números dos limites são a primeira proposta: confirmar com o negócio.**

## ADR-035 — RLS ativo, com papel restrito por `SET ROLE` (fecha o ADR-004)

Decisão: toda tabela com `organization_id` tem a política `tenant_isolation`. API e Sidekiq trocam para o papel `salesflow_app`; a organização ativa do `acts_as_tenant` vai para a sessão do banco antes da consulta, só quando muda. `without_tenant` libera todas, à vista no código. As políticas são instaladas por código depois de migrar ou de carregar o schema, porque o `schema.rb` não as guarda.
Consequências: um SQL escrito à mão sem filtro não vaza dado de outra organização. Não funciona com pgbouncer em modo transação. Como o login ainda é o do dono, uma injeção de SQL poderia voltar a ele com `RESET ROLE`; um login só com o papel restrito fecha essa brecha e fica recomendado para produção.

## ADR-036 — Monitoramento sem fornecedor

Decisão: erros não tratados viram uma linha JSON no log, sem parâmetros, e `GET /health/metrics` (com token) resume filas, Sidekiq, atrasos e RLS, respondendo 503 quando há alerta.
Consequências: qualquer monitor de disponibilidade serve. Sem agrupamento nem histórico de erros até alguém ligar um serviço em `config/initializers/error_reporting.rb`.

## ADR-037 — Arquivos em S3 ou compatível

Decisão: `ACTIVE_STORAGE_SERVICE=s3` usa a gem `aws-sdk-s3`, com tudo por variável de ambiente e `S3_ENDPOINT` para compatíveis. O bucket é privado e o download passa sempre pela API. Desenvolvimento e testes seguem no disco.
Consequências: fecha a pendência do ADR-016. Com disco local em produção, API e Sidekiq precisam dividir o volume.
