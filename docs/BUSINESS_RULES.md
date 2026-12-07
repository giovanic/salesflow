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

Registrado: criação/alteração de organização, convites (criação, reenvio, revogação, aceite), alteração/remoção de membros, criação/alteração/exclusão de funções, cadastro, login, falha de login e troca de senha; no CRM, exclusões de empresas, contatos e leads, importações iniciadas, exportações pedidas e baixadas e mudanças no pipeline. Logs são imutáveis e guardam autor, IP, request_id e o que mudou.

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
