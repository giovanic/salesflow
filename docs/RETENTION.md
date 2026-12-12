# Retenção de dados

Por quanto tempo cada dado fica guardado e o que acontece quando o prazo vence. A limpeza roda uma vez por dia, às 3h no fuso do servidor (UTC nos contêineres)
(`Privacy::RetentionScheduleJob` abre um `Privacy::RetentionJob` por organização, fila `low`), e as contagens vão para a auditoria
(`privacy.retention_run`). As regras ficam em `app/services/privacy/retention/rules.rb`; a tela é Configurações → Privacidade →
Retenção.

## Prazos fixos

| Dado | Prazo | O que acontece |
|---|---|---|
| Conteúdo bruto recebido do WhatsApp (`webhook_events.payload`) | 30 dias | O conteúdo é esvaziado; o evento fica, para não processar repetido |
| Planilhas importadas e erros por linha | 30 dias após terminar (ou após a última mudança, se nunca foi executada) | Arquivo e erros apagados; os totais ficam |
| Arquivos de exportação | 24 horas | Arquivo apagado |
| Relatórios de acesso de titulares | 7 dias | Arquivos apagados; dá para gerar de novo |
| Sessões vencidas | 30 dias após vencer | Linha apagada |
| E-mail de convites aceitos, revogados ou vencidos | 90 dias | E-mail apagado; o convite fica |
| Registros de auditoria | 5 anos | Linha apagada |
| Solicitações e incidentes concluídos | 5 anos após concluir | Linha e arquivos apagados |

## Prazos que a organização define

| Dado | Padrão | Faixa | O que acontece |
|---|---|---|---|
| Resultados da IA e comentários de avaliação | 90 dias | 30 a 365 dias | Texto apagado; consumo, custo e 👍/👎 ficam |
| Texto de conversas encerradas | desligado | 6 a 60 meses sem mensagem | Assunto e corpo viram "[removido]"; datas e situação ficam |
| Contatos parados | desligado | 12 a 60 meses sem movimento | Anonimização, igual à de uma solicitação de exclusão |

Um contato só conta como parado se não tem lead em andamento nem atividade, mensagem, reunião ou edição no prazo. Ficam de fora os
de base legal **contrato** ou **obrigação legal** e os que estão numa solicitação em aberto. Ligar a regra ou encurtar o prazo
exige confirmar o aviso, porque não dá para desfazer. A anonimização automática não cria bloqueio novo: a pessoa não pediu para
sair, o dado só venceu.

## Enquanto a organização existir

Empresas, contatos, leads, atividades, reuniões, metas e mensagens de conversas abertas ficam até a organização apagar, anonimizar
ou encerrar a conta.

## Cópias de segurança

Um dado apagado ou anonimizado continua nas cópias de segurança até elas vencerem. O prazo delas é da infraestrutura e precisa ser
definido na implantação (recomendado: 30 dias). Ao restaurar uma cópia, rode de novo as anonimizações concluídas depois da data
dela: a auditoria (`privacy_request.subject_anonymized`) e as solicitações de exclusão concluídas dizem quais são. Como a
restauração também volta essas tabelas no tempo, exporte as solicitações de exclusão concluídas antes de restaurar.
