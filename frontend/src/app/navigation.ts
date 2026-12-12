import {
  BarChart3, Building2, CalendarDays, Contact, FileSpreadsheet, Gauge, Inbox, Kanban, LayoutDashboard, ListOrdered, Megaphone,
  Plug, Settings, ShieldCheck, Sparkles, Users, UsersRound, Workflow, type LucideIcon,
} from 'lucide-react'

export type NavItem = {
  to: string
  label: string
  icon: LucideIcon
  /** Permissão exigida; com uma lista, basta ter qualquer uma delas. */
  permission?: string | string[]
  /** Sprint em que o módulo será entregue (módulos ainda não implementados). */
  sprint?: number
  summary?: string
  /** Contador do `me` mostrado ao lado do item. */
  counter?: 'inbox_unread'
}

export const navigation: NavItem[] = [
  { to: '/', label: 'Dashboard', icon: LayoutDashboard },
  { to: '/leads', label: 'Leads', icon: Kanban, permission: ['leads.read', 'leads.read_all'] },
  { to: '/contatos', label: 'Contatos', icon: Contact, permission: 'contacts.read' },
  { to: '/empresas', label: 'Empresas', icon: Building2, permission: 'companies.read' },
  { to: '/dados', label: 'Importar e exportar', icon: FileSpreadsheet, permission: ['leads.import', 'data.export'] },
  { to: '/campanhas', label: 'Campanhas', icon: Megaphone, permission: 'campaigns.read',
    summary: 'Campanhas multicanal com leads, resultados e métricas.' },
  { to: '/cadencias', label: 'Cadências', icon: Workflow, permission: 'campaigns.read',
    summary: 'Editor visual de sequências com e-mail, ligação, WhatsApp e tarefas, com pausa, retomada e interrupção automática.' },
  { to: '/caixa-de-entrada', label: 'Caixa de entrada', icon: Inbox, permission: 'inbox.read', counter: 'inbox_unread',
    summary: 'Conversas de todos os canais associadas a leads e empresas.' },
  { to: '/equipe', label: 'Equipe SDR', icon: UsersRound, permission: 'teams.read' },
  { to: '/reunioes', label: 'Reuniões', icon: CalendarDays, permission: 'meetings.read',
    summary: 'Agendamento e acompanhamento de reuniões entre SDRs, vendedores e leads.' },
  { to: '/relatorios', label: 'Relatórios', icon: BarChart3, permission: 'analytics.read',
    summary: 'Funil, reuniões e produtividade por pessoa.' },
  { to: '/copilot', label: 'AI Copilot', icon: Sparkles, permission: 'ai.use',
    summary: 'Resumo de leads, sugestões de mensagens e próximas ações — sempre com aprovação humana.' },
  { to: '/integracoes', label: 'Integrações', icon: Plug, permission: 'integrations.manage',
    summary: 'Caixas de e-mail (SMTP/IMAP) e números do WhatsApp Business (API oficial).' },
  { to: '/configuracoes', label: 'Configurações', icon: Settings },
]

export const settingsNavigation: NavItem[] = [
  { to: '/configuracoes/organizacao', label: 'Organização', icon: Building2 },
  { to: '/configuracoes/membros', label: 'Membros e convites', icon: Users, permission: 'members.read' },
  { to: '/configuracoes/funcoes', label: 'Funções e permissões', icon: UsersRound, permission: 'members.read' },
  { to: '/configuracoes/pipeline', label: 'Pipeline e tags', icon: ListOrdered, permission: 'crm.configure' },
  { to: '/configuracoes/privacidade', label: 'Privacidade (LGPD)', icon: ShieldCheck, permission: 'privacy.manage' },
  { to: '/configuracoes/ia', label: 'Inteligência artificial', icon: Sparkles, permission: 'organization.manage' },
  { to: '/configuracoes/plano', label: 'Plano e uso', icon: Gauge, permission: 'billing.manage' },
  { to: '/configuracoes/auditoria', label: 'Auditoria', icon: Settings, permission: 'audit_logs.read' },
]

export const permissionList = (permission?: string | string[]) => (permission === undefined ? [] : [permission].flat())
