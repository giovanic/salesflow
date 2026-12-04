import {
  BarChart3, Building2, CalendarDays, Inbox, LayoutDashboard, Megaphone, Plug, Settings, Sparkles,
  Users, UsersRound, Workflow, type LucideIcon,
} from 'lucide-react'

export type NavItem = {
  to: string
  label: string
  icon: LucideIcon
  permission?: string
  /** Sprint em que o módulo será entregue (módulos ainda não implementados). */
  sprint?: number
  summary?: string
}

export const navigation: NavItem[] = [
  { to: '/', label: 'Dashboard', icon: LayoutDashboard },
  { to: '/empresas', label: 'Empresas', icon: Building2, permission: 'companies.read', sprint: 2,
    summary: 'Cadastro de empresas, importação CSV/XLSX com pré-visualização, duplicidades, tags e histórico.' },
  { to: '/leads', label: 'Leads e contatos', icon: Users, permission: 'leads.read', sprint: 2,
    summary: 'Contatos, leads e pipeline configurável (novo → atribuído → em contato → qualificado → reunião → oportunidade).' },
  { to: '/campanhas', label: 'Campanhas', icon: Megaphone, permission: 'campaigns.read', sprint: 4,
    summary: 'Campanhas multicanal com leads, resultados e métricas.' },
  { to: '/cadencias', label: 'Cadências', icon: Workflow, permission: 'campaigns.read', sprint: 4,
    summary: 'Editor visual de sequências com e-mail, ligação, WhatsApp e tarefas, com pausa, retomada e interrupção automática.' },
  { to: '/caixa-de-entrada', label: 'Caixa de entrada', icon: Inbox, permission: 'inbox.read', sprint: 4,
    summary: 'Conversas de todos os canais associadas a leads e empresas.' },
  { to: '/equipe', label: 'Equipe SDR', icon: UsersRound, permission: 'teams.read', sprint: 3,
    summary: 'Equipes, distribuição de leads, metas e produtividade individual.' },
  { to: '/reunioes', label: 'Reuniões', icon: CalendarDays, permission: 'meetings.read', sprint: 3,
    summary: 'Agendamento e acompanhamento de reuniões entre SDRs, vendedores e leads.' },
  { to: '/relatorios', label: 'Relatórios', icon: BarChart3, permission: 'analytics.read', sprint: 3,
    summary: 'Conversão por etapa e campanha, produtividade por SDR, desempenho por canal.' },
  { to: '/copilot', label: 'AI Copilot', icon: Sparkles, permission: 'ai.use', sprint: 5,
    summary: 'Resumo de leads, sugestões de mensagens e próximas ações — sempre com aprovação humana.' },
  { to: '/integracoes', label: 'Integrações', icon: Plug, permission: 'integrations.manage', sprint: 4,
    summary: 'Provedores de e-mail, WhatsApp Business (API oficial) e, no futuro, calendários e telefonia.' },
  { to: '/configuracoes', label: 'Configurações', icon: Settings },
]

export const settingsNavigation: NavItem[] = [
  { to: '/configuracoes/organizacao', label: 'Organização', icon: Building2 },
  { to: '/configuracoes/membros', label: 'Membros e convites', icon: Users, permission: 'members.read' },
  { to: '/configuracoes/funcoes', label: 'Funções e permissões', icon: UsersRound, permission: 'members.read' },
  { to: '/configuracoes/auditoria', label: 'Auditoria', icon: Settings, permission: 'audit_logs.read' },
]
