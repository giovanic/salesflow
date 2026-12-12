import type {
  IncidentCategory, IncidentRisk, IncidentStatus, PrivacyMatch, PrivacyRequest, PrivacyRequestChannel, PrivacyRequestKind,
  PrivacyRequestStatus,
} from '@/lib/types'

type Tone = 'neutral' | 'brand' | 'success' | 'warning' | 'danger'

export const requestKinds: Record<PrivacyRequestKind, { label: string; hint: string }> = {
  access: { label: 'Acesso aos dados', hint: 'A pessoa quer saber quais dados temos sobre ela.' },
  information: { label: 'Informação sobre o uso', hint: 'A pessoa quer saber como usamos e com quem compartilhamos os dados.' },
  correction: { label: 'Correção', hint: 'Há um dado errado ou desatualizado.' },
  deletion: { label: 'Exclusão', hint: 'A pessoa quer que os dados dela sejam apagados.' },
  opposition: { label: 'Não ser contatada', hint: 'A pessoa não quer mais receber contato comercial.' },
}

export const requestStatuses: Record<PrivacyRequestStatus, { label: string; tone: Tone }> = {
  open: { label: 'Aberta', tone: 'warning' },
  in_progress: { label: 'Em andamento', tone: 'brand' },
  completed: { label: 'Concluída', tone: 'success' },
  rejected: { label: 'Rejeitada', tone: 'neutral' },
}

export const requestChannels: Record<PrivacyRequestChannel, string> = {
  email: 'E-mail', phone: 'Telefone', form: 'Formulário', other: 'Outro',
}

export const matchedBy: Record<PrivacyMatch['matched_by'][number], string> = {
  email: 'mesmo e-mail', phone: 'mesmo telefone', message: 'endereço usado em mensagens',
}

export const incidentStatuses: Record<IncidentStatus, { label: string; tone: Tone }> = {
  open: { label: 'Aberto', tone: 'danger' },
  contained: { label: 'Contido', tone: 'warning' },
  closed: { label: 'Encerrado', tone: 'neutral' },
}

export const incidentRisks: Record<IncidentRisk, string> = { low: 'Baixo', relevant: 'Relevante' }

export const incidentCategories: Record<IncidentCategory, string> = {
  identification: 'Identificação (nome, cargo)', contact: 'Contato (e-mail, telefone)', communications: 'Mensagens trocadas',
  commercial: 'Dados comerciais', credentials: 'Senhas e acessos', other: 'Outros',
}

export const isPending = (request: PrivacyRequest) => request.status === 'open' || request.status === 'in_progress'

/** Dias até o prazo (negativo se passou). `today` é o dia no fuso da organização. */
export const daysUntil = (dueOn: string, today: string) => Math.round((Date.parse(dueOn) - Date.parse(today)) / 86_400_000)

export function dueLabel(dueOn: string, today: string) {
  const days = daysUntil(dueOn, today)
  if (days < 0) return `Atrasada há ${-days} ${days === -1 ? 'dia' : 'dias'}`
  if (days === 0) return 'Vence hoje'
  return `Vence em ${days} ${days === 1 ? 'dia' : 'dias'}`
}

export const options = <T extends string>(labels: Record<T, string | { label: string }>) =>
  Object.entries(labels).map(([value, label]) => ({
    value, label: typeof label === 'string' ? label : (label as { label: string }).label,
  }))
