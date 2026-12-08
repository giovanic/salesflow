import { CheckSquare, Mail, MessageCircle, Phone, type LucideIcon } from 'lucide-react'
import type { Cadence, CadenceStep, StepKind } from '@/lib/types'

export const stepKinds: Record<StepKind, { label: string; icon: LucideIcon }> = {
  email: { label: 'E-mail', icon: Mail },
  whatsapp: { label: 'WhatsApp', icon: MessageCircle },
  call: { label: 'Ligação', icon: Phone },
  task: { label: 'Tarefa', icon: CheckSquare },
}

export const cadenceStatuses: Record<Cadence['status'], { label: string; tone: 'success' | 'neutral' | 'warning' }> = {
  draft: { label: 'Rascunho', tone: 'warning' },
  active: { label: 'Ativa', tone: 'success' },
  archived: { label: 'Arquivada', tone: 'neutral' },
}

export const weekdays = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb']

export const VARIABLES = [
  'contato.nome', 'contato.primeiro_nome', 'contato.cargo', 'empresa.nome', 'remetente.nome', 'remetente.assinatura',
]

/** Dia em que cada passo sai, contando as esperas desde a inscrição (o primeiro é o Dia 1). */
export function stepDays(steps: Pick<CadenceStep, 'wait_minutes'>[]): number[] {
  let elapsed = 0
  return steps.map((step) => {
    elapsed += step.wait_minutes
    return Math.floor(elapsed / 1440) + 1
  })
}

export function waitLabel(minutes: number): string {
  if (minutes === 0) return 'logo em seguida'
  const days = Math.floor(minutes / 1440)
  const hours = Math.floor((minutes % 1440) / 60)
  const parts = [days && `${days} ${days === 1 ? 'dia' : 'dias'}`, hours && `${hours} h`].filter(Boolean)
  return `${parts.join(' e ') || `${minutes} min`} depois`
}

export const minutesToTime = (minutes: number) =>
  `${String(Math.floor(minutes / 60) % 24).padStart(2, '0')}:${String(minutes % 60).padStart(2, '0')}`

export function timeToMinutes(value: string): number {
  const [hours, minutes] = value.split(':').map(Number)
  return (hours || 0) * 60 + (minutes || 0)
}

export function windowLabel(cadence: Pick<Cadence, 'send_days' | 'send_start_minute' | 'send_end_minute'>): string {
  const days = [...cadence.send_days].sort().map((day) => weekdays[day]).join(', ')
  const end = cadence.send_end_minute === 1440 ? '24:00' : minutesToTime(cadence.send_end_minute)
  return `${days} · ${minutesToTime(cadence.send_start_minute)}–${end}`
}
