# Guia do piloto

Para quem conduz os primeiros clientes: o que precisa estar pronto, como começar e como saber se deu certo.

## Antes do primeiro cliente

**Ambiente** ([OPERATIONS.md](OPERATIONS.md))
- [ ] Hospedagem, domínio e HTTPS no ar, com staging separado
- [ ] Variáveis obrigatórias definidas e chaves guardadas no cofre
- [ ] SMTP transacional com SPF, DKIM e DMARC no domínio do remetente
- [ ] Bucket privado para arquivos
- [ ] Monitor em `/health/metrics` avisando uma pessoa real
- [ ] Cópia do banco configurada e uma restauração testada

**Jurídico e LGPD**
- [ ] Contrato com cláusulas de tratamento de dados: o cliente é controlador, o SalesFlow é operador
- [ ] Lista de suboperadores: hospedagem, e-mail, Meta (WhatsApp) e Anthropic (IA, EUA)
- [ ] [INCIDENT_RESPONSE.md](INCIDENT_RESPONSE.md) revisado pelo jurídico e com os nomes preenchidos
- [ ] Política de privacidade e termos de uso publicados (ainda não existem no produto)

**Produto**
- [ ] Uma conta real de e-mail e uma de WhatsApp testadas de ponta a ponta: os testes automáticos usam o provedor sandbox
- [ ] `ANTHROPIC_API_KEY` com limite de gasto no provedor
- [ ] Valores dos planos revisados: os limites atuais são uma proposta

## Escolha do piloto

De 3 a 5 empresas, com 3 a 10 pessoas em pré-vendas, uma lista de leads própria e um gestor que use o sistema toda semana. Evite
quem trata dado sensível (saúde, crianças) ou precisa de login único (SSO), que não existe.

## Primeira semana

| Dia | Com quem | O que fazer |
|---|---|---|
| 1 | Gestor | Criar a organização, revisar as funções, convidar o time, ajustar o pipeline |
| 1 | Gestor | Integrações: conectar e-mail e WhatsApp e usar "Testar conexão" |
| 2 | Gestor e um SDR | Importar uma planilha pequena (até 100 linhas) com a base legal certa; conferir; importar o resto |
| 2 | Gestor | Criar as equipes e ligar a distribuição automática |
| 3 | Gestor e um SDR | Uma cadência curta e uma campanha com 10 leads conhecidos. Conferir envio, resposta e parada |
| 4 | SDRs | Rotina: tarefas do dia, caixa de entrada, registrar ligação, agendar reunião |
| 5 | Gestor | Relatórios e metas. Explicar Privacidade: solicitações, incidentes e retenção |

O "?" no topo de cada tela abre um tutorial curto: mostre no primeiro dia.

Avise desde o início: a caixa de entrada atualiza a cada 30 segundos; e-mails saem só em texto, sem anexo nem rastreio de abertura;
há um número de WhatsApp por organização; não há integração com agenda externa.

## O que acompanhar

| Pergunta | Onde ver | Bom sinal em 30 dias |
|---|---|---|
| O time usa? | Relatórios → produtividade | 80% das pessoas com atividade em 4 de 5 dias |
| A prospecção saiu da planilha? | Leads e importações | Nenhum lead novo fora do sistema na 3ª semana |
| As cadências ajudam? | Campanhas → resultados | Taxa de resposta igual ou maior que a de antes |
| A IA ajuda? | Inteligência artificial → consumo | Mais 👍 que 👎 e parte das sugestões marcada como usada |
| Os limites do plano servem? | Plano e uso | Ninguém acima de 80% antes do dia 20 |
| É estável? | `/health/metrics` e log de erros | Nenhum alerta por mais de 15 minutos |

As metas são pontos de partida: acerte com cada cliente os números de hoje antes de comparar.

## Rotina do piloto

- **Semanal, 30 minutos** com o gestor: o que travou, o que faltou, números acima.
- **Problemas**: peça o código do pedido (`request_id`), que aparece na mensagem de erro, e procure no log.
- **Fim, em 45 dias**: decidir juntos entre seguir (com plano), prorrogar ou encerrar.

## Se o cliente sair

1. Exportar contatos, empresas e leads (Importar e exportar) e entregar ao cliente.
2. Suspender a organização.
3. Apagar os dados no prazo do contrato. Ainda **não há** rotina para apagar uma organização inteira: é trabalho manual, feito por quem
   administra o banco, e os dados seguem nas cópias por até 30 dias.
