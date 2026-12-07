import { CalendarClock, Mail, MessageCircle, Phone, SquareCheckBig, StickyNote, type LucideIcon } from 'lucide-react'
import type { ActivityKind, ImportKind, LegalBasis, StageKind } from '@/lib/types'

export const legalBasisLabels: Record<LegalBasis, string> = {
  legitimate_interest: 'Legítimo interesse',
  consent: 'Consentimento',
  contract: 'Execução de contrato',
  legal_obligation: 'Obrigação legal',
}
export const legalBasisOptions = Object.entries(legalBasisLabels).map(([value, label]) => ({ value, label }))

export const stageKindLabels: Record<StageKind, string> = { open: 'Em andamento', won: 'Convertido', lost: 'Descartado' }

export const activityKinds: Record<ActivityKind, { label: string; icon: LucideIcon }> = {
  note: { label: 'Nota', icon: StickyNote },
  call: { label: 'Ligação', icon: Phone },
  email: { label: 'E-mail', icon: Mail },
  meeting: { label: 'Reunião', icon: CalendarClock },
  whatsapp: { label: 'WhatsApp', icon: MessageCircle },
  task: { label: 'Tarefa', icon: SquareCheckBig },
}

export const importKindLabels: Record<ImportKind, string> = { companies: 'Empresas', contacts: 'Contatos', leads: 'Leads' }

export const companySizeOptions = ['1-10', '11-50', '51-200', '201-500', '500+'].map((value) => ({ value, label: `${value} funcionários` }))

export const stateOptions = 'AC AL AP AM BA CE DF ES GO MA MT MS MG PA PB PR PE PI RJ RN RS RO RR SC SP SE TO'
  .split(' ')
  .map((value) => ({ value, label: value }))

export const historyLabels: Record<string, string> = {
  created: 'Registro criado',
  updated: 'Dados alterados',
  stage_changed: 'Mudou de etapa',
  owner_changed: 'Responsável alterado',
  tags_changed: 'Tags alteradas',
  meeting_scheduled: 'Reunião agendada',
  meeting_rescheduled: 'Reunião reagendada',
  meeting_reassigned: 'Reunião passada para outro executivo',
  meeting_held: 'Reunião realizada',
  meeting_no_show: 'Lead não compareceu à reunião',
  meeting_canceled: 'Reunião cancelada',
}

export const fieldLabels: Record<string, string> = {
  name: 'Nome', legal_name: 'Razão social', document: 'CNPJ', domain: 'Domínio', website: 'Site', phone: 'Telefone',
  segment: 'Segmento', size: 'Porte', city: 'Cidade', state: 'UF', linkedin_url: 'LinkedIn', description: 'Descrição',
  source: 'Origem', email: 'E-mail', job_title: 'Cargo', notes: 'Observações', legal_basis: 'Base legal',
  company: 'Empresa', contact: 'Contato', estimated_value: 'Valor estimado', stage: 'Etapa', owner: 'Responsável',
  tags: 'Tags', lost_reason: 'Motivo', scheduled_at: 'Data e hora', assigned_to: 'Executivo', outcome: 'Resultado',
  canceled_reason: 'Motivo do cancelamento',
}
