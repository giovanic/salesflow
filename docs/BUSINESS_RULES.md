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

Registrado: criação/alteração de organização, convites (criação, reenvio, revogação, aceite), alteração/remoção de membros, criação/alteração/exclusão de funções, cadastro, login, falha de login e troca de senha. Logs são imutáveis e guardam autor, IP, request_id e o que mudou.
