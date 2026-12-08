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
| Isolamento multi-tenant | 5 camadas (ver ARCHITECTURE.md): sessão no servidor, `require_tenant`, policies, FKs compostas, `TenantJob` |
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

## LGPD — planejado

| Item | Sprint |
|---|---|
| Origem e base legal por contato/lead | ✅ Sprint 2 (`legal_basis` obrigatório, `source` em empresas, contatos e leads) |
| Exportação autorizada e auditada (`data.export`) | ✅ Sprint 2 |
| Lista de supressão, descadastramento e consentimento por canal | ✅ Sprint 4 |
| Suboperador de IA declarado e aceito ao ligar; minimização dos dados enviados | ✅ Sprint 5 |
| Bloqueio de comunicações abrangidas por descadastramento (teste crítico 3) | ✅ Sprint 4 |
| Solicitações de titulares (acesso, correção, exclusão), retenção e exclusão de dados | 6 |
| Plano de resposta a incidentes | 6 |

Dados profissionais publicamente disponíveis **não** são tratados como liberados para qualquer finalidade: cada organização documenta a base legal da sua operação.

## AI Copilot (Sprint 5)

- **Suboperador**: a Anthropic (EUA) processa os pedidos. A IA vem desligada; ligar exige `organization.manage` e o aceite de um aviso que diz o que é enviado e o que não é; ligar, desligar e mudar limites ficam na auditoria.
- **Minimização**: cada recurso monta só o contexto de que precisa, do registro em questão e com o acesso atual da pessoa. Nunca vão e-mail, telefone, LinkedIn, CPF/CNPJ do contato nem CNPJ e telefone da empresa; números assim no meio de notas e mensagens são removidos (`Ai::Context::Scrub`). Nos insights, as pessoas vão como P1…Pn e o nome só volta na tela.
- **Injeção de prompt**: os dados do CRM vão dentro de `<dados>`, e o sistema instrui o modelo a tratá-los como dados. A defesa principal é estrutural: a IA não tem ferramentas e a saída só vira sugestão (ADR-028); o teste crítico 7 roda os oito recursos com uma mensagem maliciosa e confere que nada muda no CRM.
- **Nada em log**: prompt, contexto e resultado não vão para os logs; o log registra só recurso, id do pedido e o tipo do erro (classe, ou o caminho do esquema que falhou, sem o conteúdo). O pedido guarda o resultado e um resumo SHA-256 do prompt, não o prompt.
- **Limites**: mensal por organização (créditos, com teto do plano) e diário por pessoa, verificados antes de chamar o provedor.

## Riscos conhecidos

- RLS do PostgreSQL ainda não ativo (ADR-004). O isolamento depende hoje das camadas da aplicação e das FKs.
- Sem 2FA nem SSO (previstos para Enterprise).
- Sem monitoramento de erros externo plugado (Sprint 6).
- Pedidos de IA não têm retenção automática ainda (Sprint 6, com as demais regras de retenção).
