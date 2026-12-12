# Plano de resposta a incidentes

Vale para incidentes de segurança com dados pessoais **na plataforma** SalesFlow: vazamento, acesso indevido, perda ou alteração.
Base: LGPD, art. 48, e Resolução CD/ANPD nº 15/2024. Para incidentes **da organização cliente** (um notebook perdido, uma planilha
enviada por engano), a própria organização registra em Configurações → Privacidade → Incidentes.

Este plano precisa de revisão jurídica antes do primeiro cliente com dados reais.

## Quem faz o quê

| Papel | Responsabilidade | Pessoa |
|---|---|---|
| Responsável técnico | Confirma, contém, investiga e corrige | *a definir na implantação* |
| Encarregado (DPO) da plataforma | Classifica o risco, decide e faz as comunicações | *a definir na implantação* |
| Contato com clientes | Avisa as organizações afetadas e responde dúvidas | *a definir na implantação* |

Na maior parte dos dados, a organização cliente é a **controladora** e o SalesFlow é o **operador**. O operador avisa a controladora
sem demora; quem comunica a ANPD e os titulares é a controladora. Nos dados de conta (usuários da plataforma), o SalesFlow é
controlador e comunica por conta própria.

## Passo a passo

1. **Registrar.** Anote quando foi detectado, por quem e o que se sabe. O prazo legal começa quando se sabe que dados pessoais foram
   atingidos.
2. **Conter, em até 4 horas.** Conforme o caso: encerrar sessões (`UserSession`), trocar credenciais de integrações, desligar a IA ou
   o canal, bloquear o acesso externo. Preserve as evidências: não apague logs, auditoria nem o banco.
3. **Medir.** Quais organizações, que dados, quantas pessoas e em que período. Fontes: auditoria (`audit_logs`), logs em JSON com
   `request_id`, logs de acesso da infraestrutura.
4. **Classificar o risco.** É **relevante** se pode afetar de forma significativa os direitos das pessoas e envolve pelo menos um
   destes: dado sensível, dado de criança ou idoso, dado financeiro, senha ou credencial, dado protegido por sigilo, ou grande
   quantidade de pessoas. Na dúvida, trate como relevante.
5. **Comunicar** (tabela abaixo).
6. **Corrigir e aprender.** Em até 10 dias úteis: causa, o que foi feito e o que muda, com responsável e data.

## Prazos

| Quem avisa | Quem recebe | Prazo |
|---|---|---|
| SalesFlow | Organizações afetadas | 24 horas depois de confirmar |
| Controlador | ANPD e titulares, se o risco é relevante | 3 dias úteis depois de saber que dados pessoais foram atingidos |
| Controlador | ANPD, com as informações que faltaram | 20 dias úteis depois da comunicação |

O registro de todo incidente, comunicado ou não, é guardado por pelo menos 5 anos.

## Modelo de aviso à organização

> **Assunto: incidente de segurança com dados da sua organização no SalesFlow**
>
> Em [data e hora] identificamos [o que aconteceu, em uma frase].
>
> - Dados atingidos: [tipos de dado]
> - Pessoas atingidas na sua organização: [quantidade ou estimativa]
> - Período: [de quando a quando]
> - O que já fizemos: [contenção]
> - O que recomendamos que vocês façam: [ações]
>
> Se o risco for relevante, sua organização, como controladora, precisa comunicar a ANPD e os titulares em até 3 dias úteis a partir
> deste aviso. Registre o incidente em Configurações → Privacidade → Incidentes para acompanhar o prazo.
>
> Próxima atualização: [data e hora]. Contato: [nome, e-mail e telefone].

## Depois do incidente

Registre: linha do tempo, causa, dados e pessoas atingidos, comunicações feitas (com data), correções e o que muda. Guarde junto as
evidências usadas.
