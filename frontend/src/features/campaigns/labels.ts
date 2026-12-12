import type { CampaignStatus, EnrollmentStatus, StopReason } from '@/lib/types'
import type { CallOutcome } from './api'

type Tone = 'neutral' | 'brand' | 'success' | 'warning' | 'danger'

export const campaignStatuses: Record<CampaignStatus, { label: string; tone: Tone }> = {
  draft: { label: 'Rascunho', tone: 'warning' },
  running: { label: 'Em andamento', tone: 'success' },
  paused: { label: 'Pausada', tone: 'neutral' },
  finished: { label: 'Encerrada', tone: 'neutral' },
}

export const enrollmentStatuses: Record<EnrollmentStatus, { label: string; tone: Tone }> = {
  active: { label: 'Ativa', tone: 'success' },
  paused: { label: 'Pausada', tone: 'warning' },
  completed: { label: 'Concluída', tone: 'brand' },
  stopped: { label: 'Interrompida', tone: 'neutral' },
}

export const stopReasons: Record<StopReason, string> = {
  replied: 'Respondeu',
  meeting_booked: 'Reunião agendada',
  lead_closed: 'Lead ganho ou perdido',
  opted_out: 'Descadastro',
  bounced: 'E-mail devolvido',
  manual: 'Encerrada manualmente',
  campaign_finished: 'Campanha encerrada',
  contact_missing: 'Sem contato',
  privacy: 'Titular anonimizado (LGPD)',
}

/** Motivos da prévia de inclusão, no plural ("12 já estão em outra cadência"). */
export const skipReasons: Record<string, (count: number) => string> = {
  already_enrolled: (count) => `${count} ${count === 1 ? 'já está' : 'já estão'} em outra cadência`,
  lead_closed: (count) => `${count} ${count === 1 ? 'ganho ou perdido' : 'ganhos ou perdidos'}`,
  no_contact: (count) => `${count} sem contato`,
  not_eligible: (count) => `${count} sem canal permitido (descadastro, sem endereço ou sem consentimento)`,
}

export const callOutcomes: Record<CallOutcome, string> = {
  answered: 'Atendeu',
  no_answer: 'Não atendeu',
  voicemail: 'Caixa postal',
  wrong_number: 'Número errado',
  do_not_call: 'Pediu para não ligar',
}

export const formatRate = (rate: number | null | undefined) =>
  rate == null ? '—' : `${rate.toLocaleString('pt-BR', { maximumFractionDigits: 1 })}%`
