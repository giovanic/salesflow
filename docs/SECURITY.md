# Segurança e LGPD

## Implementado (Sprint 1)

| Tema | Como |
|---|---|
| Autenticação | `has_secure_password` (bcrypt), `authenticate_by` (resistente a timing), sessões em tabela revogáveis |
| Cookie de sessão | assinado, `httpOnly`, `SameSite=Lax`, `Secure` em staging/produção; nenhum token no `localStorage` |
| CSRF | API JSON + `SameSite=Lax` + SPA e API na mesma origem (proxy). CORS só é ativado se `CORS_ORIGINS` for definido |
| Força bruta | `rate_limit` do Rails 8 (cache em Redis) em login, cadastro, redefinição e convites |
| Enumeração de contas | mensagens iguais no login e na redefinição |
| Autorização | Pundit obrigatório (`verify_authorized`), negar por padrão, escalada de privilégio bloqueada no serviço |
| Isolamento multi-tenant | 6 camadas (ver ARCHITECTURE.md): sessão no servidor, `require_tenant`, policies, FKs compostas, `TenantJob` e RLS no PostgreSQL |
| Tokens | convites: aleatórios de 256 bits, só o SHA-256 no banco; redefinição de senha: token assinado que expira em 15 min e invalida após o uso |
| Redirecionamento aberto | `?next=` aceita apenas caminhos internos |
| Logs | parâmetros sensíveis filtrados (`password`, `token`, `email`, `phone`, `cpf`, `cnpj`, `document`…); JSON estruturado em produção |
| Cabeçalhos (nginx) | CSP restritiva, `X-Frame-Options: DENY`, `nosniff`, `Referrer-Policy: no-referrer` |
| HTTPS | `force_ssl` + `assume_ssl` em staging/produção (exceto health checks) |
| Credenciais | nada no repositório: `credentials.yml.enc`/`master.key` removidos; tudo por variável de ambiente. Credenciais de integrações (senhas SMTP/IMAP, tokens do WhatsApp) gravadas com Active Record Encryption e nunca devolvidas pela API |
| Auditoria | `audit_logs` imutável com autor, IP e request_id |
| Exportação de dados (Sprint 2) | permissão `data.export`, mesmo escopo da listagem revalidado no job, arquivo só para quem pediu, expira em 24 h, pedido e download auditados |
| Injeção de fórmula em CSV | células exportadas que começam com `=`, `+`, `-`, `@`, tab ou CR recebem `'` na frente |
| Upload de planilhas | só `.csv`, `.txt` e `.xlsx` (validado pela extensão), até 10 MB e 50 mil linhas, 30 importações por hora por usuário; arquivo lido no job, nunca executado |
| Webhooks do WhatsApp (Sprint 4) | URL com token aleatório por conta; `X-Hub-Signature-256` (HMAC-SHA256 com o app secret, comparação em tempo constante) obrigatório — assinatura inválida recebe 401 e nada é gravado; evento de outro número do mesmo app da Meta (`metadata.phone_number_id` diferente do da conta) é descartado; eventos únicos por conta; limite de requisições |
| Rotas públicas de descadastro (Sprint 4) | token cifrado e assinado (AES-256-GCM) com organização, canal e endereço: o link não expõe o endereço e descadastra exatamente quem recebeu; a página mostra o endereço mascarado; abrir não descadastra (só o clique ou o POST de um clique); limite de requisições |
| Envio de comunicações (Sprint 4) | supressão e consentimento verificados ao enfileirar e antes de entregar; descadastro e "SAIR" respeitados também em respostas manuais |
| Dependências | `brakeman`, `bundle-audit` e `npm audit` no CI. Ruby 3.4.13 (o 3.4.8 tem CVE crítica apontada pelo Brakeman) |

## LGPD

| Item | Como |
|---|---|
| Base legal e origem por contato e lead | `legal_basis` obrigatório, `source` em empresas, contatos e leads |
| Exportação autorizada e auditada | `data.export`, 24 h, só para quem pediu |
| Descadastro, consentimento por canal e supressão | Verificados ao enfileirar e antes de entregar (teste crítico 3) |
| Solicitações de titulares (Sprint 7) | Registro com prazo de 15 dias, identidade conferida antes de agir, relatório de acesso por 7 dias, anonimização e oposição; tudo auditado, com `privacy.manage` |
| Exclusão (Sprint 7) | Anonimização em todas as tabelas (ADR-031); o endereço continua bloqueado por um resumo (ADR-032, teste crítico 9) |
| Retenção (Sprint 7) | Limpeza diária por organização: [RETENTION.md](RETENTION.md) |
| Incidentes (Sprint 7) | Registro com o prazo de 3 dias úteis e plano da plataforma: [INCIDENT_RESPONSE.md](INCIDENT_RESPONSE.md) |
| Suboperador de IA | Declarado e aceito ao ligar; dados enviados são minimizados |

Dados profissionais publicamente disponíveis **não** são tratados como liberados para qualquer finalidade: cada organização documenta a base legal da sua operação.

## Isolamento no banco (Sprint 7)

Row Level Security em toda tabela com `organization_id` (ADR-035). Mesmo um SQL escrito à mão sem filtro só enxerga e só grava a organização ativa; sem organização ativa, não enxerga nada. A suíte de testes inteira roda no CI com o papel restrito, e `/health/metrics` acusa `rls_off` se ele for desligado.

## Planos e limites (Sprint 7)

Convites, campanhas e integrações são verificados com a organização travada: duas pessoas ao mesmo tempo não passam do limite. No de leads, dois cadastros simultâneos podem passar por um ou dois, de propósito.

## AI Copilot (Sprint 5)

- **Suboperador**: a Anthropic (EUA) processa os pedidos. A IA vem desligada; ligar exige `organization.manage` e o aceite de um aviso que diz o que é enviado e o que não é; ligar, desligar e mudar limites ficam na auditoria.
- **Minimização**: cada recurso monta só o contexto de que precisa, do registro em questão e com o acesso atual da pessoa. Nunca vão e-mail, telefone, LinkedIn, CPF/CNPJ do contato nem CNPJ e telefone da empresa; números assim no meio de notas e mensagens são removidos (`Ai::Context::Scrub`). Nos insights, as pessoas vão como P1…Pn e o nome só volta na tela.
- **Injeção de prompt**: os dados do CRM vão dentro de `<dados>`, e o sistema instrui o modelo a tratá-los como dados. A defesa principal é estrutural: a IA não tem ferramentas e a saída só vira sugestão (ADR-028); o teste crítico 7 roda os oito recursos com uma mensagem maliciosa e confere que nada muda no CRM.
- **Nada em log**: prompt, contexto e resultado não vão para os logs; o log registra só recurso, id do pedido e o tipo do erro (classe, ou o caminho do esquema que falhou, sem o conteúdo). O pedido guarda o resultado e um resumo SHA-256 do prompt, não o prompt.
- **Limites**: mensal por organização (créditos, com teto do plano) e diário por pessoa, verificados antes de chamar o provedor.

## Riscos conhecidos

- O login do banco ainda é o do dono das tabelas: uma injeção de SQL poderia desfazer o papel restrito. Recomendado um login próprio em produção (ADR-035).
- Sem 2FA nem SSO (previstos para Enterprise).
- O limite de login é por IP (10 tentativas em 3 minutos): protege contra força bruta, mas um time grande entrando ao mesmo tempo pela mesma rede pode ser barrado por alguns minutos.
- Sem serviço de monitoramento de erros nem histórico de alertas: há log estruturado e `/health/metrics`, mas alguém precisa ligar um monitor (ADR-036).
- Cópias do banco dependem da infraestrutura; um dado anonimizado continua nelas até vencerem ([RETENTION.md](RETENTION.md)).
- Não há rotina para apagar uma organização inteira quando o cliente sai.
- Nenhum teste de invasão foi feito por terceiros.
