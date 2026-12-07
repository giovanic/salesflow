/**
 * Períodos de relatório e de metas, em datas locais (AAAA-MM-DD). O servidor interpreta as datas no
 * fuso da organização. Semana vai de segunda a domingo.
 */
export type PeriodPreset = 'today' | 'last7' | 'week' | 'month' | 'last_month' | 'custom'
export type GoalPeriod = 'week' | 'month'

export const presetLabels: Record<PeriodPreset, string> = {
  today: 'Hoje',
  last7: 'Últimos 7 dias',
  week: 'Esta semana',
  month: 'Este mês',
  last_month: 'Mês anterior',
  custom: 'Personalizado',
}

const pad = (value: number) => String(value).padStart(2, '0')
export const toIsoDate = (date: Date) => `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`
export const parseIsoDate = (iso: string) => {
  const [year, month, day] = iso.split('-').map(Number)
  return new Date(year, month - 1, day)
}

const addDays = (date: Date, days: number) => new Date(date.getFullYear(), date.getMonth(), date.getDate() + days)
const mondayOf = (date: Date) => addDays(date, -((date.getDay() + 6) % 7))
const monthStart = (date: Date, offset = 0) => new Date(date.getFullYear(), date.getMonth() + offset, 1)
const monthEnd = (date: Date, offset = 0) => new Date(date.getFullYear(), date.getMonth() + offset + 1, 0)

export function presetRange(preset: Exclude<PeriodPreset, 'custom'>, today: Date = new Date()): { from: string; to: string } {
  switch (preset) {
    case 'today':
      return { from: toIsoDate(today), to: toIsoDate(today) }
    case 'last7':
      return { from: toIsoDate(addDays(today, -6)), to: toIsoDate(today) }
    case 'week':
      return { from: toIsoDate(mondayOf(today)), to: toIsoDate(addDays(mondayOf(today), 6)) }
    case 'month':
      return { from: toIsoDate(monthStart(today)), to: toIsoDate(monthEnd(today)) }
    case 'last_month':
      return { from: toIsoDate(monthStart(today, -1)), to: toIsoDate(monthEnd(today, -1)) }
  }
}

export const goalPeriodStart = (period: GoalPeriod, date: Date = new Date()) =>
  toIsoDate(period === 'week' ? mondayOf(date) : monthStart(date))

export function shiftGoalPeriod(period: GoalPeriod, startsOn: string, offset: number) {
  const start = parseIsoDate(startsOn)
  return toIsoDate(period === 'week' ? addDays(start, offset * 7) : monthStart(start, offset))
}

/** Fim (inclusivo) do período de uma meta. */
export const goalPeriodEnd = (period: GoalPeriod, startsOn: string) => {
  const start = parseIsoDate(startsOn)
  return toIsoDate(period === 'week' ? addDays(start, 6) : monthEnd(start))
}

const monthFormat = new Intl.DateTimeFormat('pt-BR', { month: 'long', year: 'numeric' })
const dayMonth = new Intl.DateTimeFormat('pt-BR', { day: '2-digit', month: '2-digit' })
const fullDate = new Intl.DateTimeFormat('pt-BR', { day: '2-digit', month: '2-digit', year: 'numeric' })

export function periodLabel(period: GoalPeriod, startsOn: string) {
  const start = parseIsoDate(startsOn)
  if (period === 'month') return monthFormat.format(start)
  return `${dayMonth.format(start)} a ${fullDate.format(addDays(start, 6))}`
}
