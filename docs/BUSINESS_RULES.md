# Regras de negócio

## Contas e sessões

- E-mail único (sem diferenciar maiúsculas); senha de 10 a 72 caracteres.
- Login com mensagem igual para e-mail inexistente e senha errada; tentativas falhas são auditadas.
- Sessão dura 30 dias, é revogável no servidor (logout) e **todas** são encerradas ao redefinir a senha.
- Pedido de redefinição responde igual exista ou não a conta; o link vale 15 minutos e deixa de valer após o uso.

## Organizações

- Quem cria a organização vira **proprietário**, e ela nasce com as 6 funções padrão.
- `slug` gerado do nome e único; CNPJ opcional, guardado só com dígitos (14); fuso horário IANA (padrão `America/Sao_Paulo`).
- Organização suspensa: some da lista do usuário, não pode ser ativada e seus jobs são descartados.
- Uma pessoa pode participar de várias organizações e troca a ativa pelo seletor.

## Funções e permissões

- Permissões vêm de um catálogo fixo (`Permissions::CATALOG`); funções guardam subconjuntos.
- **Proprietário** tem sempre todas as permissões, inclusive as que surgirem no futuro, e sua função não é editável.
- Funções padrão: permissões editáveis, nome e chave fixos, não podem ser excluídas.
- Funções personalizadas: criadas, editadas e excluídas por quem tem `roles.manage`; não é possível excluir função em uso por membro ou convite pendente.
- **Sem escalada de privilégio:** ninguém concede (em convite, troca de função ou edição de função) permissão que não possui. Só proprietários concedem a função de proprietário.

## Membros

- Ninguém altera ou remove a própria participação.
- Só proprietários alteram ou removem outro proprietário.
- A organização **nunca fica sem proprietário ativo**; a verificação trava as linhas de proprietários para resistir a alterações simultâneas.
- Suspender ou remover tira o acesso na próxima requisição (a participação é revalidada a cada chamada).

## Convites

- Válidos por 7 dias. Só um convite aberto por e-mail e organização; se o anterior expirou, ele é revogado e um novo é criado.
- Não é possível convidar quem já é membro.
- Só o resumo SHA-256 do token fica no banco. O token é gerado dentro do job de envio, então nunca passa pela fila em claro.
- Reenviar gera link novo e invalida o anterior.
- Aceitar exige estar logado com o **mesmo e-mail** do convite; o aceite é travado contra uso duplo.

## Auditoria

Registrado: criação/alteração de organização, convites (criação, reenvio, revogação, aceite), alteração/remoção de membros, criação/alteração/exclusão de funções, cadastro, login, falha de login e troca de senha; no CRM, exclusões de empresas, contatos e leads, importações iniciadas, exportações pedidas e baixadas e mudanças no pipeline; na privacidade, cada passo das solicitações, incidentes, prazos e execuções da retenção; e a troca de plano. Logs são imutáveis (a anonimização troca os valores pessoais por "[removido]" e a retenção apaga depois de 5 anos) e guardam autor, IP, request_id e o que mudou.

## CRM

- **Empresa:** nome obrigatório; CNPJ opcional, só dígitos e único na organização; domínio normalizado (sem `www.` e sem protocolo); site recebe `https://` se vier sem. Não pode ser excluída enquanto tiver leads. Ao excluir, os contatos ficam sem empresa; as atividades só da empresa são apagadas e as ligadas a contato ou lead permanecem neles.
- **Contato:** nome e **base legal (LGPD) obrigatórios** (legítimo interesse, consentimento, execução de contrato, obrigação legal); e-mail único na organização. Não pode ser excluído enquanto tiver leads.
- **Lead:** precisa de contato ou empresa (pode criar os dois junto). Entra na primeira etapa em andamento se nenhuma for escolhida. Um contato tem no máximo um lead em andamento. Etapa de descarte exige motivo. O responsável precisa ser membro ativo.
- **Visibilidade:** com `leads.read` a pessoa vê e edita só os leads de que é responsável; com `leads.read_all`, todos. Definir ou trocar o responsável exige `leads.assign`.
- **Pipeline:** sempre existe ao menos uma etapa em andamento; excluir etapa com leads exige escolher para onde movê-los. Mudanças de etapa ficam no histórico do lead.
- **Atividades:** registradas em lead, contato ou empresa por quem pode editar o registro; só o autor edita ou exclui a própria atividade. Tarefas têm prazo e podem ser concluídas. Atividade em lead atualiza a "última atividade" dele.
- **Tags:** até 20 por registro; o nome é único na organização (sem diferenciar maiúsculas). Digitar uma tag nova num cadastro a cria; renomear, colorir e excluir exige `crm.configure`.
- **Importação:** exige `leads.import` e permissão de edição de cada tabela gravada. Linhas com erro não impedem as outras; duplicados são ignorados ou atualizados, conforme a escolha. A base legal escolhida vale para os contatos novos.
- **Exportação:** exige `data.export` e leitura do recurso; respeita a visibilidade de leads de quem pede; arquivo disponível por 24 h só para quem pediu.

## Equipes

- Criar, editar e excluir equipe e mudar membros exige `teams.manage`; ver, `teams.read`. Nome único por organização (sem diferenciar maiúsculas).
- Cada pessoa está em **no máximo uma equipe**; só membros ativos entram. O gestor da equipe é informativo: não dá permissão nenhuma.
- Remover alguém da organização tira a pessoa da equipe; suspender a mantém na equipe, mas fora do rodízio.
- Excluir equipe deixa os membros sem equipe e apaga as metas da equipe; se era a equipe padrão, a distribuição automática desliga.
- Criação, alteração (inclusive membros, equipe padrão e distribuição) e exclusão vão para a auditoria.

## Distribuição de leads

- **Em lote:** exige `leads.assign`; até 500 leads por vez, todos visíveis para quem pede (um lead fora do alcance cancela o lote). Destino: uma pessoa (membro ativo) **ou** uma equipe, repartida em rodízio entre quem recebe leads. Lead que já é da pessoa sorteada não conta como troca. O lote vai para a auditoria e cada troca para o histórico do lead.
- **Automática:** vale para lead criado sem responsável quando quem cria escolhe "Distribuir automaticamente" (cadastro ou importação) e tem `leads.assign`. Usa a equipe padrão, que precisa ter a distribuição ligada. Sem ninguém elegível, o lead fica sem responsável e a tela avisa. Quem não escolhe distribuir continua como responsável do lead que criou.
- **Rodízio:** elegíveis são os membros da equipe que recebem leads e estão ativos na organização, em ordem fixa; cada lead vai para o seguinte ao último atendido, com a equipe travada durante a escolha (dois leads simultâneos não caem na mesma pessoa por engano).

## Reuniões

- Agendar exige `meetings.manage` e poder ver o lead; o executivo responsável precisa ser membro ativo. Só uma reunião agendada por lead de cada vez. Agendar **não** muda a etapa do lead.
- Editar, reagendar, trocar o executivo, cancelar e marcar a situação: quem agendou, o executivo responsável, o dono do lead ou quem tem `leads.read_all` (sempre com `meetings.manage`). Só reuniões agendadas mudam; reunião concluída não volta a agendada.
- Realizada e não compareceu só depois do horário de início; cancelar exige motivo. Realizada atualiza a "última atividade" do lead.
- Agendamento, reagendamento, troca de executivo e cada situação ficam no histórico do lead.
- **Visibilidade:** com `meetings.read` a pessoa vê as reuniões que agendou, que vai conduzir ou dos leads de que é dona; com `leads.read_all` ou `analytics.read_team`, todas. O executivo de uma reunião vê o lead dela **só para leitura**, em qualquer situação da reunião, e perde o acesso se a reunião passar para outro executivo.
- Horários exibidos, agrupados e digitados no fuso da organização. "Próximas" traz as agendadas desde o início de hoje (as que já começaram ainda esperam resultado).

## Metas

- Criar, alterar, copiar e excluir exige `teams.manage`. Ver: quem gere equipes ou tem `analytics.read_team` vê todas; os demais, as próprias e as da própria equipe.
- Uma meta é de uma pessoa **ou** de uma equipe, para um indicador, semanal (começa na segunda) ou mensal (começa no dia 1), com alvo inteiro maior que zero. Não há duas metas iguais para o mesmo alvo, indicador e período; ao editar, só o alvo muda.
- O progresso é calculado na hora. O de equipe soma quem está na equipe **hoje**, também em períodos passados.
- "Copiar do período anterior" cria as metas que ainda não existem no período atual.

## Indicadores

| Indicador | De quem | Data que conta |
|---|---|---|
| Atividades registradas | autor | quando ocorreu (tarefa: quando foi concluída) |
| Ligações | autor | quando ocorreu |
| Reuniões agendadas | quem agendou | criação da reunião |
| Reuniões realizadas | quem agendou | horário da reunião, situação realizada |
| Leads convertidos | dono do lead na conversão | entrada numa etapa convertida (histórico) |
| Reuniões recebidas (executivo) | executivo | horário da reunião, exceto canceladas |
| Reuniões realizadas como executivo | executivo | horário da reunião, situação realizada |

- Períodos em datas do fuso da organização, de 1 a 366 dias.
- Com `analytics.read` a pessoa vê só os próprios números; filtros de equipe e pessoa enviados por quem não tem `analytics.read_team` são ignorados (a resposta indica `ignored_filters`). Com `analytics.read_team`, toda a organização, uma equipe ou uma pessoa.
- O funil mostra os leads em cada etapa agora; convertidos e descartados contam eventos do período. Carteira: leads em andamento, recebidos no período e parados há mais de 7 dias.
- A produtividade lista quem está em alguma equipe e qualquer pessoa com número diferente de zero; metas aparecem quando o período é exatamente uma semana ou um mês.

## Integrações (Sprint 4)

- Tudo exige `integrations.manage`. Provedores: e-mail `smtp_imap` ou `sandbox`; WhatsApp `whatsapp_cloud` ou `sandbox`. Uma conta padrão por canal; uma caixa de e-mail por pessoa (opcional).
- A API nunca devolve credenciais (só `has_credentials`); editar sem mandar a senha mantém a atual. Criar, alterar, excluir e testar vão para a auditoria, sem credenciais.
- Remetente de e-mail: a caixa ativa do dono do lead; sem ela, a padrão. WhatsApp: a conta padrão. Sem conta ativa, o passo é pulado (`no_channel_account`).
- Conta em `error` (credencial recusada) não envia: as mensagens esperam na fila até um teste de conexão bem-sucedido.
- Sandbox: e-mail sai pelo SMTP da aplicação (Mailpit em desenvolvimento); WhatsApp só é registrado; a conversa oferece simular resposta, entrega e falha.

## Consentimento e supressão

- Consentimento por contato e canal (`email`, `whatsapp`, `phone`): `opted_in` ou `opted_out`, com origem. Muda quem edita o contato; vai para o histórico do contato.
- **Supressão vale pelo endereço**, não pelo contato: excluir e importar o contato de novo não libera o envio. Motivos: descadastro, bounce, reclamação, manual, "SAIR" no WhatsApp. Lista em `/configuracoes/privacidade` (`privacy.manage`); incluir e remover (com motivo) são auditados.
- Pode enviar? Verificado ao enfileirar **e de novo antes de entregar**:
  - e-mail: endereço, fora da supressão, consentimento diferente de `opted_out` (qualquer base legal);
  - WhatsApp: telefone válido, fora da supressão e consentimento `opted_in` (política da Meta);
  - ligação: telefone, fora da supressão, sem `opted_out`.
- Descadastro pelo link do e-mail (página pública que só descadastra no clique, ou POST de um clique pelo cabeçalho), "SAIR/PARAR/STOP/CANCELAR/DESCADASTRAR" no WhatsApp (com confirmação automática) ou "pediu para não ligar": grava a supressão e o consentimento `opted_out` e interrompe as cadências do contato. Descadastrado não recebe nem resposta manual.
- O link de descadastro aponta para o **endereço** que recebeu o e-mail (cifrado no link), não para o contato: vale mesmo se o contato for excluído ou trocar de e-mail.
- WhatsApp: número brasileiro de celular casa com e sem o nono dígito (a Meta às vezes manda sem); "SAIR" suprime o número que escreveu e o cadastrado no contato.

## Cadências

- Ver exige `campaigns.read`; criar, editar, ativar, arquivar e duplicar, `campaigns.manage`.
- Passos: e-mail, WhatsApp (sempre modelo aprovado), ligação e tarefa, cada um com espera desde o anterior. Janela de envio (dias e horário) no fuso da organização; e-mail e WhatsApp só saem dentro dela, ligação e tarefa nascem a qualquer hora com prazo na próxima abertura.
- Variáveis: `{{contato.nome}}`, `{{contato.primeiro_nome}}`, `{{contato.cargo}}`, `{{empresa.nome}}`, `{{remetente.nome}}`, `{{remetente.assinatura}}`, com padrão opcional (`{{contato.primeiro_nome|tudo bem}}`). Variável desconhecida impede salvar.
- Cadência usada por campanha já iniciada não muda os passos; "Duplicar" cria uma cópia em rascunho.
- Todo e-mail a contato (cadência ou resposta) leva assinatura e rodapé de descadastro; sem imagem de rastreamento. A assinatura traz o logo da organização (ou a inicial dela), o nome, as linhas do campo Assinatura da caixa e o nome da organização. O nome é o de quem assina no fim do texto (quem enviou ou dono do lead) ou, sem isso, o nome de remetente da caixa; o que o texto já traz no fim não se repete.
- O logo vai dentro do e-mail, não por link. Só PNG no servidor (a tela converte JPG e WebP e reduz); SVG não entra. Enviar e remover exige `organization.manage` e fica na auditoria.

## Campanhas e inscrições

- Ver exige `campaigns.read`; criar, iniciar, pausar, retomar, encerrar e adicionar leads, `campaigns.manage` (e ver os leads).
- Adicionar até 500 leads por vez, com prévia: entram ou ficam de fora por motivo (já em outra cadência, ganho ou perdido, sem contato, sem canal permitido no primeiro passo). Um lead só tem **uma inscrição ativa ou pausada** em todas as campanhas e entra no máximo uma vez em cada campanha.
- Campanha em andamento: o primeiro passo sai na hora (dentro da janela). Em rascunho: quando a campanha for iniciada (exige cadência ativa).
- Pausar a campanha suspende o motor para ela; retomar nunca dispara atrasados em rajada (o passo vencido sai no próximo horário da janela). Encerrar interrompe todas as inscrições (`campaign_finished`).
- Por lead: pausar, retomar e encerrar (`manual`), por quem gerencia campanhas ou edita o lead.
- Um passo nunca executa duas vezes. Passo de ligação ou tarefa cria uma tarefa para o dono do lead e **a cadência espera a tarefa ser concluída**. Passo de ligação para telefone que não pode receber ligação (suprimido, `opted_out`, sem telefone) é pulado sem tarefa.
- Na hora de entregar a mensagem de um passo, de novo: fora da janela ou com o limite diário da conta atingido, ela espera a próxima abertura da janela; com a inscrição ou a campanha pausadas, espera (reconfere a cada 30 min); inscrição removida, interrompida ou que já terminou mas teve resposta, reunião ou lead fechado depois do passo → cancelada.
- Interrupções automáticas: resposta em qualquer canal (`replied`), reunião agendada (`meeting_booked`, se ligado na cadência), lead ganho ou perdido (`lead_closed`), descadastro (`opted_out`), bounce permanente (`bounced`). A mensagem já na fila de uma inscrição interrompida é cancelada na entrega. Inscrição, interrupção e conclusão vão para o histórico do lead.
- Resultados: inscritos, contatados (receberam ao menos uma mensagem), responderam (contatados cujo contato escreveu depois do primeiro envio e até 14 dias após o fim da cadência; a taxa nunca passa de 100%) e taxa de resposta (responderam ÷ contatados), reuniões e convertidos depois da inscrição, descadastros, mensagens por canal e interrupções por motivo.

## Caixa de entrada

- Exige `inbox.read`; a visibilidade é a do lead (conversa sem lead só com `leads.read_all`). Abrir a conversa zera as não lidas; o menu mostra o total de não lidas.
- Responder exige `inbox.reply` e poder editar o lead. E-mail sai pela mesma conta, no mesmo fio, com rodapé de descadastro. WhatsApp em texto livre só até 24 h depois da última mensagem do contato; depois, só modelo aprovado. Responder reabre a conversa.
- Leitura IMAP: um e-mail que não dá para gravar é reportado e pulado, sem travar a caixa.
- Toda mensagem recebida atualiza a conversa e a última atividade do lead e interrompe as cadências do contato.

## Ligações

- "Registrar ligação" (ficha do lead ou tarefa do passo): resultado (atendeu, não atendeu, caixa postal, número errado, pediu para não ligar) e anotações; grava a atividade `call` (conta nos indicadores) e conclui a tarefa do passo, que libera o próximo passo.
- "Pediu para não ligar" suprime o telefone e interrompe a cadência.

## AI Copilot (Sprint 5)

- **Ativação**: a IA vem desligada. Quem tem `organization.manage` liga em Configurações → Inteligência artificial, depois de aceitar o aviso (provedor Anthropic, EUA; vão nome, cargo, empresa, etapa, notas, atividades e mensagens do registro em questão; não vão e-mail, telefone, LinkedIn nem CPF/CNPJ; os resultados ficam gravados no SalesFlow). Ligar, desligar e mudar limite vão para a auditoria. Desligada, nenhum pedido é aceito (`ai_disabled`) e as telas escondem os botões.
- **Quem usa**: `ai.use` (dono, admin, gestor, SDR e executivo por padrão; leitor não). Cada recurso exige também o acesso de sempre ao registro: ver o lead (resumo, próxima ação, qualificação), ver a conversa (análise), responder a conversa (sugestão de resposta; no WhatsApp só dentro da janela de 24 h), editar a cadência (rascunho do passo), ver a reunião (preparação). Insights da equipe exigem `ai.insights` e `analytics.read_team`.
- **Limites**: mensal por organização, em créditos (1 crédito = US$ 0,01 de custo do provedor; padrão 3.000, até o teto do plano), e diário por pessoa, em pedidos (padrão 100). O custo máximo estimado fica reservado ao pedir; vale o custo real ao terminar. Ao bater um limite, o pedido é recusado (`ai_limit_reached`) com a data em que renova, e o provedor não é chamado. Pedido reaproveitado não custa nem conta no diário.
- **Reaproveitamento**: o mesmo pedido (pessoa, recurso, registro e dados iguais) feito nas últimas 24 h devolve o resultado guardado; "Gerar de novo" faz um novo.
- **Pedidos são da pessoa**: cada um vê os próprios pedidos e resultados. Quem perde o acesso ao registro antes do pedido rodar recebe falha (`forbidden`), sem resultado.
- **O que cada sugestão permite** (sempre pelas rotas e permissões de sempre, depois de a pessoa conferir):
  - Resumo e qualificação: ler; a qualificação pode virar uma nota na ficha.
  - Próxima ação: abre o formulário já preenchido de ligação, tarefa, reunião, mudança de etapa ou descarte (com o motivo), ou copia o rascunho de e-mail/WhatsApp.
  - Análise da conversa: ler; se o contato pediu para sair, a tela leva ao consentimento do contato (o descadastro continua manual).
  - Sugestão de resposta e rascunho do passo: "Usar" preenche o campo; enviar e salvar continuam com a pessoa.
  - Preparação de reunião e insights: ler; cada insight leva ao relatório do período.
- **Feedback e uso**: 👍/👎 (com comentário opcional no 👎) e "usado" ficam no pedido e alimentam as taxas de útil e de uso no consumo. Não mudam nada no CRM.
- **Consumo**: quem tem `organization.manage` ou `analytics.read_team` vê o mês da organização (créditos, reservas, por recurso e por pessoa); os demais veem só o próprio consumo e os pedidos de hoje.


## Privacidade (Sprint 7)

- Tudo exige `privacy.manage` (proprietário, administrador e gestor comercial por padrão) e vai para a auditoria.
- **Solicitações de titulares**: acesso, informação, correção, exclusão e oposição. Prazo de 15 dias corridos a partir do recebimento; a lista ordena pelo prazo e destaca as atrasadas. Gerar relatório, anonimizar e bloquear exigem **identidade conferida**. O sistema não escreve ao titular: quem atende responde pelo canal em que recebeu e cola a resposta. Recusar exige motivo.
- **Relatório de acesso**: gerado em segundo plano, em HTML e JSON, disponível por 7 dias.
- **Exclusão é anonimização**, irreversível, com o nome do contato digitado para confirmar. Nome, endereços, textos, histórico e resultados da IA somem; etapa, valores, datas e pessoas ficam, então relatórios e metas não mudam. As cadências param e as mensagens na fila são canceladas.
- A pessoa removida **continua bloqueada** em e-mail, WhatsApp e ligação, mesmo se for importada de novo. Esse bloqueio não pode ser retirado da lista.
- **Oposição**: bloqueia todos os canais e interrompe as cadências, sem apagar o cadastro.
- **Incidentes**: registro com risco baixo ou relevante. O relevante mostra o prazo de 3 dias úteis (sem contar feriados) até ANPD e titulares estarem marcados como avisados.
- **Retenção**: roda sozinha todo dia. Prazos e exceções em [RETENTION.md](RETENTION.md).

## Planos e limites (Sprint 7)

| | Piloto | Starter | Growth | Business | Enterprise |
|---|---|---|---|---|---|
| Preço por mês | sem custo | R$ 197 | R$ 397 | R$ 797 | sob consulta |
| Pessoas | 20 | 3 | 10 | 30 | sem limite |
| Leads | 20.000 | 2.000 | 10.000 | 50.000 | sem limite |
| Campanhas em andamento ou pausadas | 10 | 3 | 10 | 30 | sem limite |
| Mensagens por mês | 10.000 | 2.000 | 10.000 | 40.000 | sem limite |
| Integrações | 10 | 2 | 5 | 15 | sem limite |
| Créditos de IA por mês | 10.000 | 500 | 1.500 | 4.000 | sem limite |

Os preços vêm do PRD; os números dos limites são a primeira proposta, a confirmar com o negócio.

- Toda organização começa no **Piloto**, que não aparece para quem está em outro plano. Ver plano e uso exige `billing.manage` (só o proprietário, por padrão).
- O limite **só barra o que é novo**: convidar ou reativar pessoa, criar ou importar lead, iniciar campanha, conectar conta. Editar, pausar, retomar e responder continuam. Mudar para um plano menor não apaga nem trava nada.
- Pessoas somam membros ativos e convites pendentes. Na importação, as linhas acima do limite entram no relatório de erros; as outras são gravadas.
- **Mensagens esgotadas**: os passos de e-mail e WhatsApp das cadências esperam um dia e tentam de novo, até o mês virar ou o plano mudar. Responder uma conversa não é barrado, mas conta no uso.
- **IA**: vale o menor entre o teto do plano, o teto da plataforma (`AI_MONTHLY_CREDITS_MAX`) e o limite que a organização escolheu.
- Não há cobrança automática: o time do SalesFlow troca o plano, e a troca fica na auditoria.
