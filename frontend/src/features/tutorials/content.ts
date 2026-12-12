import {
  ArrowRightLeft, BarChart3, Bot, Building2, CalendarCheck, CalendarDays, CheckCircle2, ClipboardList, Copy, Download,
  Eye, FileSpreadsheet, Filter, Gauge, History, Image, Inbox, KeyRound, Kanban, ListChecks, ListOrdered, Lock, Mail,
  MessageCircle, MousePointerClick, Pause, Phone, Plug, Search, Send, Settings, ShieldCheck, Sparkles, Tags,
  Target, ThumbsUp, Timer, Upload, UserPlus, Users, UsersRound, Workflow, type LucideIcon,
} from 'lucide-react'
import { matchPath } from 'react-router'

export type TutorialStep = {
  title: string
  /** Cartões com ícone, um por ideia. */
  items?: Array<{ icon: LucideIcon; text: string }>
  /** Palavras-chave em caixa alta, abaixo dos cartões. */
  tags?: string[]
  /** Texto de apoio no fim do passo. */
  text?: string
}

export type Tutorial = { path: string; title: string; steps: TutorialStep[] }

/** Um tutorial por tela do app logado. O `path` segue o formato das rotas do router. */
export const tutorials: Tutorial[] = [
  {
    path: '/',
    title: 'Dashboard',
    steps: [
      {
        title: 'Para que serve',
        items: [
          { icon: Gauge, text: 'A visão geral da organização assim que você entra.' },
          { icon: ListChecks, text: '"Primeiros passos" mostra o que falta preparar antes de prospectar.' },
        ],
        text: 'Comece por aqui todo dia: o que está pendente aparece primeiro.',
      },
      {
        title: 'Primeiros passos',
        items: [
          { icon: Building2, text: 'Complete o perfil da empresa.' },
          { icon: UserPlus, text: 'Convide a equipe e dê a cada pessoa a função certa.' },
          { icon: Upload, text: 'Cadastre ou importe os primeiros leads.' },
        ],
        text: 'Cada item leva direto à tela onde ele se resolve.',
      },
      {
        title: 'Pelo menu',
        items: [
          { icon: Kanban, text: 'Leads, contatos e empresas: o CRM.' },
          { icon: Workflow, text: 'Cadências, campanhas e caixa de entrada: a comunicação.' },
          { icon: BarChart3, text: 'Equipe, reuniões e relatórios: a operação.' },
        ],
        text: 'Em qualquer tela, o "?" no topo abre o tutorial dela.',
      },
    ],
  },
  {
    path: '/leads',
    title: 'Leads',
    steps: [
      {
        title: 'Para que serve',
        items: [
          { icon: Kanban, text: 'Todas as oportunidades em andamento, etapa por etapa.' },
          { icon: Eye, text: 'Você vê os leads de que é responsável; quem tem a permissão de ver todos vê a organização inteira.' },
        ],
        tags: ['Quadro', 'Lista', 'Filtros'],
        text: 'Um lead é uma oportunidade com um contato ou uma empresa.',
      },
      {
        title: 'Quadro e lista',
        items: [
          { icon: MousePointerClick, text: 'No quadro, arraste o cartão para mudar o lead de etapa.' },
          { icon: ListChecks, text: 'Na lista, marque vários leads para ações em lote.' },
        ],
        text: 'Mover para uma etapa de descarte pede o motivo. Toda mudança fica no histórico do lead.',
      },
      {
        title: 'Encontrar o que importa',
        items: [
          { icon: Search, text: 'Busque pelo contato, e-mail ou empresa.' },
          { icon: Filter, text: 'Filtre por etapa, responsável, situação e tag; os filtros ficam no endereço da página.' },
        ],
      },
      {
        title: 'Ações em lote',
        items: [
          { icon: Users, text: 'Distribua leads para uma pessoa ou para uma equipe, em rodízio.' },
          { icon: Workflow, text: 'Adicione à campanha: a prévia mostra quem fica de fora e por quê.' },
        ],
        text: 'Até 500 leads por vez.',
      },
      {
        title: 'Novo lead',
        items: [
          { icon: UserPlus, text: '"Novo lead" cria o contato e a empresa junto, se ainda não existirem.' },
          { icon: Users, text: '"Distribuir automaticamente" manda para a equipe padrão, em rodízio.' },
        ],
        text: 'Um contato tem no máximo um lead em andamento.',
      },
    ],
  },
  {
    path: '/leads/:id',
    title: 'Ficha do lead',
    steps: [
      {
        title: 'Tudo sobre a oportunidade',
        items: [
          { icon: ClipboardList, text: 'Dados do lead, do contato e da empresa, etapa e responsável.' },
          { icon: History, text: 'A linha do tempo junta atividades, mudanças de etapa e reuniões.' },
        ],
      },
      {
        title: 'Registrar o trabalho',
        items: [
          { icon: ListChecks, text: 'Notas e tarefas com prazo; tarefa concluída conta nos indicadores.' },
          { icon: Phone, text: '"Registrar ligação" grava o resultado e as anotações da ligação.' },
          { icon: CalendarDays, text: '"Agendar reunião" escolhe o executivo que vai conduzir.' },
        ],
      },
      {
        title: 'Comunicação',
        items: [
          { icon: Workflow, text: 'O bloco Cadência mostra o passo atual, com pausar e retomar.' },
          { icon: MessageCircle, text: 'O bloco Conversas leva às mensagens de e-mail e WhatsApp do lead.' },
        ],
      },
      {
        title: 'Copilot',
        items: [
          { icon: Sparkles, text: 'Resumo, próxima ação e qualificação gerados pela IA a partir do histórico.' },
          { icon: CheckCircle2, text: 'A sugestão abre o formulário preenchido; nada muda até você salvar.' },
          { icon: ThumbsUp, text: 'Avalie com 👍 ou 👎 para melhorar as próximas sugestões.' },
        ],
        text: 'Aparece quando a IA está ligada na organização.',
      },
    ],
  },
  {
    path: '/contatos',
    title: 'Contatos',
    steps: [
      {
        title: 'Para que serve',
        items: [
          { icon: Users, text: 'As pessoas com quem sua equipe conversa.' },
          { icon: ShieldCheck, text: 'Cada contato guarda a base legal (LGPD) e o consentimento por canal.' },
        ],
      },
      {
        title: 'Cadastro',
        items: [
          { icon: UserPlus, text: 'Nome e base legal são obrigatórios; o e-mail é único na organização.' },
          { icon: Building2, text: 'Ligue o contato à empresa dele.' },
          { icon: Tags, text: 'Use tags para agrupar; digitar uma tag nova a cria.' },
        ],
      },
      {
        title: 'Busca',
        items: [
          { icon: Search, text: 'Procure por nome, e-mail ou telefone e filtre por base legal ou tag.' },
          { icon: MousePointerClick, text: 'Clique no nome para abrir a ficha.' },
        ],
      },
    ],
  },
  {
    path: '/contatos/:id',
    title: 'Ficha do contato',
    steps: [
      {
        title: 'Dados e histórico',
        items: [
          { icon: ClipboardList, text: 'Dados do contato, empresa, tags e os leads dele.' },
          { icon: History, text: 'Atividades registradas no contato e nos leads.' },
        ],
      },
      {
        title: 'Consentimento',
        items: [
          { icon: Mail, text: 'Por canal: e-mail, WhatsApp e telefone.' },
          { icon: ShieldCheck, text: 'WhatsApp só sai para quem deu consentimento.' },
          { icon: Lock, text: 'Descadastro vale para o endereço, mesmo que o contato seja excluído e importado de novo.' },
        ],
      },
      {
        title: 'Novo lead',
        items: [
          { icon: UserPlus, text: 'Crie um lead para o contato direto da ficha.' },
          { icon: Kanban, text: 'Ele não pode ter dois leads em andamento ao mesmo tempo.' },
        ],
      },
    ],
  },
  {
    path: '/empresas',
    title: 'Empresas',
    steps: [
      {
        title: 'Para que serve',
        items: [
          { icon: Building2, text: 'As contas que sua equipe prospecta.' },
          { icon: Users, text: 'Cada empresa reúne seus contatos e leads.' },
        ],
      },
      {
        title: 'Cadastro',
        items: [
          { icon: ClipboardList, text: 'Só o nome é obrigatório; CNPJ é opcional e único na organização.' },
          { icon: Tags, text: 'Segmento, porte, site e tags ajudam a filtrar.' },
        ],
      },
      {
        title: 'Busca',
        items: [
          { icon: Search, text: 'Procure por nome, domínio ou CNPJ, filtre por tag e ordene a lista.' },
          { icon: MousePointerClick, text: 'Clique no nome para abrir a ficha.' },
        ],
        text: 'Empresa com leads não pode ser excluída.',
      },
    ],
  },
  {
    path: '/empresas/:id',
    title: 'Ficha da empresa',
    steps: [
      {
        title: 'Visão da conta',
        items: [
          { icon: Building2, text: 'Dados da empresa e tags.' },
          { icon: Users, text: 'Contatos e leads da empresa, com acesso rápido a cada um.' },
        ],
      },
      {
        title: 'Histórico',
        items: [
          { icon: History, text: 'Notas e tarefas registradas na empresa.' },
          { icon: ListChecks, text: 'Registre o que acontece com a conta como um todo.' },
        ],
      },
      {
        title: 'Novos registros',
        items: [
          { icon: UserPlus, text: 'Adicione contatos e crie leads sem sair da ficha.' },
        ],
      },
    ],
  },
  {
    path: '/dados',
    title: 'Importar e exportar',
    steps: [
      {
        title: 'Para que serve',
        items: [
          { icon: Upload, text: 'Trazer leads, contatos e empresas de planilhas CSV ou XLSX.' },
          { icon: Download, text: 'Levar seus dados para fora em CSV.' },
        ],
      },
      {
        title: 'Importações',
        items: [
          { icon: FileSpreadsheet, text: '"Nova importação" guia pelo arquivo, colunas, opções e prévia.' },
          { icon: ListChecks, text: 'A lista mostra cada importação, quantas linhas entraram e quantas deram erro.' },
        ],
      },
      {
        title: 'Exportações',
        items: [
          { icon: Download, text: 'O arquivo é gerado em segundo plano e fica disponível por 24 horas.' },
          { icon: Lock, text: 'Só quem pediu baixa, e a exportação respeita os leads que você pode ver.' },
        ],
      },
    ],
  },
  {
    path: '/dados/importar',
    title: 'Nova importação',
    steps: [
      {
        title: '1. Arquivo',
        items: [
          { icon: FileSpreadsheet, text: 'Escolha o tipo de registro e envie a planilha (CSV ou XLSX).' },
        ],
      },
      {
        title: '2. Colunas',
        items: [
          { icon: ArrowRightLeft, text: 'Diga em qual campo cada coluna entra; sugerimos pelo nome do cabeçalho.' },
        ],
      },
      {
        title: '3. Opções',
        items: [
          { icon: ShieldCheck, text: 'A base legal (LGPD) vale para os contatos novos.' },
          { icon: Copy, text: 'Duplicados: ignorar ou atualizar.' },
          { icon: Users, text: 'Responsável padrão, ou distribuição automática pela equipe padrão.' },
        ],
      },
      {
        title: '4. Pré-visualização',
        items: [
          { icon: Eye, text: 'Veja o resultado das primeiras linhas sem gravar nada.' },
          { icon: Upload, text: '"Importar planilha" processa o arquivo inteiro em segundo plano.' },
        ],
        text: 'Linhas com erro não impedem as outras.',
      },
    ],
  },
  {
    path: '/dados/importacoes/:id',
    title: 'Importação',
    steps: [
      {
        title: 'Acompanhamento',
        items: [
          { icon: Timer, text: 'O andamento atualiza sozinho enquanto o arquivo é processado.' },
          { icon: CheckCircle2, text: 'No fim, quantas linhas entraram, foram atualizadas, ignoradas ou falharam.' },
        ],
      },
      {
        title: 'Linhas com erro',
        items: [
          { icon: ListChecks, text: 'Cada linha com erro mostra o motivo.' },
          { icon: Upload, text: 'Corrija na planilha e importe só essas linhas de novo.' },
        ],
      },
      {
        title: 'Importar de novo',
        items: [
          { icon: Copy, text: 'Com "ignorar duplicados", o que já entrou não é criado outra vez.' },
          { icon: ClipboardList, text: 'Com "atualizar", os registros existentes recebem os dados da planilha.' },
        ],
      },
    ],
  },
  {
    path: '/equipe',
    title: 'Equipe SDR',
    steps: [
      {
        title: 'Para que serve',
        items: [
          { icon: UsersRound, text: 'Organizar as pessoas em equipes, com um gestor cada.' },
          { icon: Target, text: 'Definir metas semanais ou mensais por pessoa ou por equipe.' },
        ],
      },
      {
        title: 'Equipes',
        items: [
          { icon: Users, text: 'Cada pessoa está em no máximo uma equipe.' },
          { icon: ArrowRightLeft, text: 'Marque quem recebe leads: o rodízio distribui entre essas pessoas.' },
          { icon: Settings, text: 'A equipe padrão recebe os leads com distribuição automática.' },
        ],
      },
      {
        title: 'Metas',
        items: [
          { icon: Target, text: 'Escolha o indicador (atividades, ligações, reuniões, convertidos…) e o alvo.' },
          { icon: Copy, text: '"Copiar do período anterior" cria as metas que ainda faltam.' },
          { icon: BarChart3, text: 'O progresso é calculado na hora.' },
        ],
      },
    ],
  },
  {
    path: '/reunioes',
    title: 'Reuniões',
    steps: [
      {
        title: 'Para que serve',
        items: [
          { icon: CalendarDays, text: 'As reuniões que você agendou, que vai conduzir ou dos seus leads.' },
          { icon: Eye, text: 'O executivo vê o lead da reunião só para leitura.' },
        ],
      },
      {
        title: 'Acompanhar',
        items: [
          { icon: Filter, text: 'Filtre por situação, período, quem agendou e o executivo.' },
          { icon: Timer, text: '"Próximas" traz as agendadas desde o início de hoje.' },
        ],
        text: 'Horários sempre no fuso da organização.',
      },
      {
        title: 'Depois da reunião',
        items: [
          { icon: CalendarCheck, text: 'Marque como realizada ou não compareceu (só depois do horário).' },
          { icon: CalendarDays, text: 'Reagende ou cancele (cancelar pede motivo).' },
        ],
        text: 'Cada mudança fica no histórico do lead.',
      },
      {
        title: 'Preparar com IA',
        items: [
          { icon: Sparkles, text: '"Preparar reunião" reúne contexto, dores, perguntas e riscos.' },
        ],
        text: 'Aparece quando a IA está ligada na organização.',
      },
    ],
  },
  {
    path: '/relatorios',
    title: 'Relatórios',
    steps: [
      {
        title: 'Por que medimos',
        items: [
          { icon: Target, text: 'Estamos perto das metas do período?' },
          { icon: Kanban, text: 'Onde os leads estão parando no funil?' },
          { icon: Users, text: 'Quem precisa de ajuda esta semana?' },
        ],
        tags: ['Funil', 'Reuniões', 'Produtividade'],
        text: 'Para responder com dados, não com achismo.',
      },
      {
        title: 'Filtros',
        items: [
          { icon: CalendarDays, text: 'Período: hoje, últimos 7 dias, semana, mês ou personalizado.' },
          { icon: UsersRound, text: 'Equipe e pessoa, para quem vê os números da equipe.' },
        ],
        text: 'Sem essa permissão, você vê os seus números.',
      },
      {
        title: 'Funil e reuniões',
        items: [
          { icon: Kanban, text: 'O funil mostra os leads em cada etapa agora; clique para ver a lista.' },
          { icon: CalendarCheck, text: 'Reuniões do período por situação.' },
        ],
      },
      {
        title: 'Produtividade',
        items: [
          { icon: ListOrdered, text: 'Uma linha por pessoa; clique no cabeçalho para ordenar.' },
          { icon: Target, text: 'Com o período de uma semana ou um mês, as metas aparecem na célula.' },
        ],
      },
    ],
  },
  {
    path: '/caixa-de-entrada/:id?',
    title: 'Caixa de entrada',
    steps: [
      {
        title: 'Para que serve',
        items: [
          { icon: Inbox, text: 'Respostas de e-mail e WhatsApp dos seus leads, em um só lugar.' },
          { icon: Eye, text: 'Você vê as conversas dos leads que pode ver.' },
        ],
      },
      {
        title: 'Organizar',
        items: [
          { icon: Filter, text: 'Filtre por canal, situação, não lidas e "só as minhas".' },
          { icon: CheckCircle2, text: 'Abrir a conversa marca como lida; feche as que já resolveu.' },
        ],
      },
      {
        title: 'Responder',
        items: [
          { icon: Send, text: 'A resposta sai pela mesma conta, no mesmo fio.' },
          { icon: Timer, text: 'No WhatsApp, texto livre só até 24 h depois da última mensagem do contato; depois, só modelo aprovado.' },
        ],
        text: 'Toda mensagem recebida interrompe a cadência do contato.',
      },
      {
        title: 'Com a IA',
        items: [
          { icon: Bot, text: '"Analisar" mostra intenção, sentimento e objeções da conversa.' },
          { icon: Sparkles, text: '"Sugerir resposta" escreve um rascunho no tom escolhido; "Usar" preenche a mensagem.' },
        ],
        text: 'Você sempre revisa antes de enviar.',
      },
    ],
  },
  {
    path: '/campanhas',
    title: 'Campanhas',
    steps: [
      {
        title: 'Para que serve',
        items: [
          { icon: Workflow, text: 'Uma campanha põe um grupo de leads para percorrer uma cadência.' },
          { icon: BarChart3, text: 'Os resultados aparecem ao vivo.' },
        ],
      },
      {
        title: 'Criar',
        items: [
          { icon: ClipboardList, text: 'Dê um nome e escolha uma cadência ativa.' },
          { icon: Send, text: '"Iniciar" começa os envios; pause, retome ou encerre quando quiser.' },
        ],
      },
      {
        title: 'Colocar leads',
        items: [
          { icon: ListChecks, text: 'Na lista de leads, marque os leads e use "Adicionar à campanha".' },
          { icon: ShieldCheck, text: 'Descadastrados, sem consentimento ou já em outra cadência ficam de fora.' },
        ],
      },
    ],
  },
  {
    path: '/campanhas/:id',
    title: 'Campanha',
    steps: [
      {
        title: 'Resultados',
        items: [
          { icon: BarChart3, text: 'Contatados, taxa de resposta, reuniões, convertidos e descadastros.' },
          { icon: Mail, text: 'Mensagens por canal e o motivo de cada interrupção.' },
        ],
      },
      {
        title: 'Leads da campanha',
        items: [
          { icon: ListChecks, text: 'Cada lead com a situação e o próximo passo.' },
          { icon: Pause, text: 'Pause, retome ou interrompa um lead sozinho.' },
        ],
      },
      {
        title: 'Interrupções automáticas',
        items: [
          { icon: MessageCircle, text: 'Resposta em qualquer canal.' },
          { icon: CalendarDays, text: 'Reunião agendada, lead ganho ou perdido.' },
          { icon: Lock, text: 'Descadastro ou e-mail que voltou.' },
        ],
      },
    ],
  },
  {
    path: '/cadencias',
    title: 'Cadências',
    steps: [
      {
        title: 'Para que serve',
        items: [
          { icon: Workflow, text: 'O roteiro de contatos: e-mail, WhatsApp, ligação e tarefa, com esperas entre eles.' },
          { icon: Copy, text: 'A mesma cadência pode ser usada por várias campanhas.' },
        ],
      },
      {
        title: 'Situações',
        items: [
          { icon: ClipboardList, text: 'Rascunho para montar; ativa para usar em campanhas; arquivada para guardar.' },
          { icon: Lock, text: 'Em uso por uma campanha iniciada, os passos ficam travados: use "Duplicar".' },
        ],
      },
      {
        title: 'Começar',
        items: [
          { icon: MousePointerClick, text: '"Nova cadência" abre o editor em linha do tempo.' },
        ],
      },
    ],
  },
  {
    path: '/cadencias/:id',
    title: 'Editor de cadência',
    steps: [
      {
        title: 'Janela de envio',
        items: [
          { icon: CalendarDays, text: 'Dias da semana e horário, no fuso da organização.' },
          { icon: Timer, text: 'Fora da janela, o passo espera a próxima abertura.' },
        ],
      },
      {
        title: 'Passos',
        items: [
          { icon: Mail, text: 'E-mail com assunto e variáveis, como {{contato.primeiro_nome}}.' },
          { icon: MessageCircle, text: 'WhatsApp só com modelo aprovado.' },
          { icon: Phone, text: 'Ligação e tarefa viram pendências para o responsável do lead.' },
        ],
        text: 'Cada passo espera os dias e horas definidos depois do anterior.',
      },
      {
        title: 'Conferir',
        items: [
          { icon: Eye, text: 'A pré-visualização mostra os passos com as variáveis de um lead real.' },
          { icon: Sparkles, text: '"Escrever com IA" sugere o e-mail do passo (com a IA ligada).' },
        ],
      },
      {
        title: 'Quando para',
        items: [
          { icon: MessageCircle, text: 'Resposta, reunião, lead ganho ou perdido, descadastro e bounce interrompem a sequência.' },
        ],
      },
    ],
  },
  {
    path: '/integracoes',
    title: 'Integrações',
    steps: [
      {
        title: 'Para que serve',
        items: [
          { icon: Plug, text: 'Conectar as contas que enviam e recebem mensagens.' },
        ],
        tags: ['E-mail', 'WhatsApp', 'Sandbox'],
      },
      {
        title: 'E-mail',
        items: [
          { icon: Mail, text: 'SMTP para enviar e IMAP para ler as respostas a cada minuto.' },
          { icon: Users, text: 'Uma caixa da empresa ou uma por pessoa.' },
        ],
      },
      {
        title: 'WhatsApp',
        items: [
          { icon: MessageCircle, text: 'API oficial (Cloud API): copie a URL do webhook e o token para o painel da Meta.' },
          { icon: ListChecks, text: '"Sincronizar modelos" traz os modelos aprovados.' },
        ],
      },
      {
        title: 'Segurança e testes',
        items: [
          { icon: KeyRound, text: 'Credenciais ficam criptografadas e nunca voltam para a tela.' },
          { icon: Plug, text: '"Testar conexão" confere a conta.' },
          { icon: Bot, text: 'O provedor Sandbox simula envios e respostas sem sair nada.' },
        ],
      },
    ],
  },
  {
    path: '/copilot',
    title: 'AI Copilot',
    steps: [
      {
        title: 'Para que serve',
        items: [
          { icon: Sparkles, text: 'A IA sugere; uma pessoa confere e decide. Ela nunca muda dados sozinha.' },
          { icon: Bot, text: 'Nas telas: resumo e próxima ação do lead, resposta na caixa de entrada, preparação de reunião.' },
        ],
      },
      {
        title: 'Insights',
        items: [
          { icon: BarChart3, text: 'Destaques, pontos de atenção e recomendações sobre os números da equipe no período.' },
          { icon: MousePointerClick, text: '"Ver no relatório" abre os números que embasam cada item.' },
        ],
        text: 'Para quem vê os números da equipe e tem a permissão de insights.',
      },
      {
        title: 'Consumo',
        items: [
          { icon: Gauge, text: 'Créditos usados no mês contra o limite da organização.' },
          { icon: ThumbsUp, text: 'Por recurso: quantas sugestões foram úteis e quantas foram usadas.' },
        ],
        text: 'Sem a visão da equipe, você vê só o seu consumo e os pedidos de hoje.',
      },
      {
        title: 'Histórico',
        items: [
          { icon: History, text: 'Seus pedidos à IA, com situação, créditos e avaliação.' },
          { icon: Filter, text: 'Filtre por recurso e abra o registro de origem.' },
        ],
      },
    ],
  },
  {
    path: '/configuracoes/organizacao',
    title: 'Organização',
    steps: [
      {
        title: 'Dados da organização',
        items: [
          { icon: Building2, text: 'Nome, CNPJ, segmento e porte.' },
          { icon: CalendarDays, text: 'O fuso horário vale para janelas de envio, reuniões e relatórios.' },
          { icon: Image, text: 'O logo aparece na assinatura dos e-mails enviados aos contatos.' },
        ],
      },
      {
        title: 'Várias organizações',
        items: [
          { icon: ArrowRightLeft, text: 'Se você participa de mais de uma, troque pelo seletor no topo.' },
          { icon: Lock, text: 'Os dados de uma nunca aparecem na outra.' },
        ],
      },
      {
        title: 'Configurações',
        items: [
          { icon: Settings, text: 'No menu ao lado: membros, funções, pipeline, privacidade, IA e auditoria.' },
        ],
        text: 'Cada página aparece para quem tem a permissão dela.',
      },
    ],
  },
  {
    path: '/configuracoes/membros',
    title: 'Membros e convites',
    steps: [
      {
        title: 'Membros',
        items: [
          { icon: Users, text: 'Quem participa da organização e com qual função.' },
          { icon: Pause, text: 'Suspender tira o acesso na hora; remover tira a pessoa da organização.' },
        ],
        text: 'Ninguém altera a própria participação, e sempre fica um proprietário ativo.',
      },
      {
        title: 'Convites',
        items: [
          { icon: Mail, text: 'Convide pelo e-mail já com a função.' },
          { icon: Timer, text: 'O convite vale 7 dias; reenviar gera um link novo.' },
        ],
      },
      {
        title: 'Sem escalada',
        items: [
          { icon: ShieldCheck, text: 'Você só concede permissões que você mesmo tem.' },
        ],
      },
    ],
  },
  {
    path: '/configuracoes/funcoes',
    title: 'Funções e permissões',
    steps: [
      {
        title: 'Funções',
        items: [
          { icon: UsersRound, text: 'Seis funções padrão: proprietário, admin, gestor, SDR, executivo e leitor.' },
          { icon: UserPlus, text: 'Crie funções personalizadas com o conjunto de permissões que quiser.' },
        ],
      },
      {
        title: 'Permissões',
        items: [
          { icon: ListChecks, text: 'Agrupadas por módulo: CRM, equipe, comunicação, relatórios, IA, configurações.' },
          { icon: Eye, text: '"Ver todos os leads" é o que separa ver só os seus de ver a organização inteira.' },
        ],
      },
      {
        title: 'Regras',
        items: [
          { icon: Lock, text: 'O proprietário tem sempre tudo e não é editável.' },
          { icon: ShieldCheck, text: 'Função em uso por membro ou convite não pode ser excluída.' },
        ],
      },
    ],
  },
  {
    path: '/configuracoes/pipeline',
    title: 'Pipeline e tags',
    steps: [
      {
        title: 'Etapas',
        items: [
          { icon: ListOrdered, text: 'As colunas do quadro de leads, na ordem do seu processo.' },
          { icon: CheckCircle2, text: 'Cada etapa é em andamento, convertida ou de descarte.' },
        ],
        text: 'Sempre existe ao menos uma etapa em andamento.',
      },
      {
        title: 'Mudanças',
        items: [
          { icon: ArrowRightLeft, text: 'Use Subir e Descer para reordenar e renomeie quando quiser.' },
          { icon: Kanban, text: 'Excluir etapa com leads pede para onde movê-los.' },
        ],
      },
      {
        title: 'Tags',
        items: [
          { icon: Tags, text: 'Renomeie, mude a cor ou exclua tags usadas em leads, contatos e empresas.' },
          { icon: ClipboardList, text: 'Etapas de descarte pedem o motivo ao mover o lead.' },
        ],
      },
    ],
  },
  {
    path: '/configuracoes/privacidade',
    title: 'Privacidade (LGPD)',
    steps: [
      {
        title: 'Solicitações de titulares',
        items: [
          { icon: UserPlus, text: 'Registre aqui o pedido de quem quer ver, corrigir ou apagar os próprios dados.' },
          { icon: Timer, text: 'O prazo é de 15 dias a partir do recebimento; o menu mostra quantas faltam atender.' },
        ],
      },
      {
        title: 'Incidentes',
        items: [
          { icon: ClipboardList, text: 'Registre todo vazamento, perda ou acesso indevido, mesmo de risco baixo.' },
          { icon: ShieldCheck, text: 'Risco relevante exige avisar a ANPD e os titulares em 3 dias úteis.' },
        ],
      },
      {
        title: 'Retenção',
        items: [
          { icon: History, text: 'Define por quanto tempo cada dado fica guardado; o que vence é apagado de madrugada.' },
          { icon: Eye, text: 'A prévia mostra quanto seria apagado hoje, antes de salvar.' },
        ],
      },
      {
        title: 'Descadastros',
        items: [
          { icon: Lock, text: 'Endereços que não recebem mensagens, mesmo se o contato for importado de novo.' },
          { icon: Mail, text: 'Entram pelo link do e-mail, e-mail que voltou, "SAIR" no WhatsApp ou à mão.' },
          { icon: Phone, text: 'Também por "Pediu para não ligar" numa ligação.' },
        ],
        text: 'Remover um endereço exige motivo e fica na auditoria.',
      },
    ],
  },
  {
    path: '/configuracoes/privacidade/solicitacoes/:id',
    title: 'Atender uma solicitação',
    steps: [
      {
        title: 'Identidade',
        items: [
          { icon: ShieldCheck, text: 'Confirme que quem pediu é mesmo o titular. Os outros passos só abrem depois.' },
          { icon: Lock, text: 'Na dúvida, rejeite com o motivo "identidade não confirmada".' },
        ],
      },
      {
        title: 'Contatos',
        items: [
          { icon: Search, text: 'O sistema procura pelo e-mail e pelo telefone; marque os que são da pessoa.' },
        ],
      },
      {
        title: 'Ação',
        items: [
          { icon: Download, text: 'Acesso: gera um relatório com tudo o que há sobre a pessoa, disponível por 7 dias.' },
          { icon: UsersRound, text: 'Exclusão: anonimiza os dados. Não dá para desfazer.' },
          { icon: Pause, text: 'Não ser contatada: bloqueia e-mail, WhatsApp e ligação.' },
        ],
      },
      {
        title: 'Resposta',
        items: [
          { icon: Send, text: 'Responda ao titular pelo canal em que ele pediu; o SalesFlow não envia nada.' },
          { icon: CheckCircle2, text: 'Registre o que foi respondido e conclua.' },
        ],
      },
    ],
  },
  {
    path: '/configuracoes/plano',
    title: 'Plano e uso',
    steps: [
      {
        title: 'Para que serve',
        items: [
          { icon: Gauge, text: 'Mostra quanto do plano a organização já usa: pessoas, leads, campanhas, mensagens, integrações e IA.' },
        ],
      },
      {
        title: 'Ao chegar no limite',
        items: [
          { icon: UserPlus, text: 'Convites, leads, campanhas e integrações novos param; o que já existe continua funcionando.' },
          { icon: Sparkles, text: 'Mensagens e créditos de IA voltam no começo do mês; até lá, as cadências esperam.' },
        ],
      },
      {
        title: 'Para liberar espaço',
        items: [
          { icon: Users, text: 'Revogue convites parados, suspenda quem saiu do time ou encerre campanhas antigas.' },
          { icon: MessageCircle, text: 'Ou fale com o time do SalesFlow para mudar de plano.' },
        ],
      },
    ],
  },
  {
    path: '/configuracoes/ia',
    title: 'Inteligência artificial',
    steps: [
      {
        title: 'Ligar a IA',
        items: [
          { icon: Sparkles, text: 'A IA vem desligada; ligar exige aceitar o aviso de dados.' },
          { icon: ShieldCheck, text: 'O aviso diz o que vai ao provedor e o que nunca vai (e-mail, telefone, documentos).' },
        ],
        text: 'Ligar, desligar e mudar limites ficam na auditoria.',
      },
      {
        title: 'Limites',
        items: [
          { icon: Gauge, text: 'Limite mensal da organização, em créditos, até o teto do plano.' },
          { icon: Timer, text: 'Limite diário de pedidos por pessoa.' },
        ],
      },
      {
        title: 'Consumo do mês',
        items: [
          { icon: BarChart3, text: 'Créditos usados, por recurso e por pessoa.' },
          { icon: ThumbsUp, text: 'Taxas de sugestões úteis e usadas.' },
        ],
      },
    ],
  },
  {
    path: '/configuracoes/auditoria',
    title: 'Auditoria',
    steps: [
      {
        title: 'Para que serve',
        items: [
          { icon: History, text: 'O registro imutável das ações administrativas da organização.' },
          { icon: Lock, text: 'Ninguém edita nem apaga uma entrada.' },
        ],
      },
      {
        title: 'O que fica registrado',
        items: [
          { icon: Users, text: 'Membros, convites, funções e logins.' },
          { icon: Download, text: 'Exclusões no CRM, importações e exportações.' },
          { icon: ShieldCheck, text: 'Equipes, descadastros removidos e configurações da IA.' },
        ],
      },
      {
        title: 'Leitura',
        items: [
          { icon: ListOrdered, text: 'Do mais recente: quando, quem, a ação, os detalhes e o IP.' },
        ],
      },
    ],
  },
]

/** O tutorial da tela aberta, pelo endereço (a rota mais específica vem antes na lista). */
export function findTutorial(pathname: string): Tutorial | undefined {
  return tutorials.find((tutorial) => matchPath({ path: tutorial.path, end: true }, pathname))
}
