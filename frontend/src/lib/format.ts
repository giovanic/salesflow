const dateTime = new Intl.DateTimeFormat('pt-BR', { dateStyle: 'short', timeStyle: 'short' })
const date = new Intl.DateTimeFormat('pt-BR', { dateStyle: 'medium' })

export const formatDateTime = (iso: string) => dateTime.format(new Date(iso))
export const formatDate = (iso: string) => date.format(new Date(iso))

const day = new Intl.DateTimeFormat('pt-BR', { dateStyle: 'short', timeZone: 'UTC' })
/** Data sem hora (AAAA-MM-DD) → "25/12/2026", sem trocar o dia pelo fuso do navegador. */
export const formatDay = (value: string) => day.format(new Date(`${value}T00:00:00Z`))

export function initials(name: string): string {
  const parts = name.trim().split(/\s+/)
  return ((parts[0]?.[0] ?? '') + (parts.length > 1 ? (parts.at(-1)?.[0] ?? '') : '')).toUpperCase()
}

const currency = new Intl.NumberFormat('pt-BR', { style: 'currency', currency: 'BRL', maximumFractionDigits: 0 })
export const formatCurrency = (value: number | null | undefined) => (value == null ? '—' : currency.format(value))

/** CNPJ só com dígitos → 12.345.678/0001-90 */
export function formatCnpj(document: string | null | undefined) {
  if (!document || document.length !== 14) return document ?? ''
  return document.replace(/^(\d{2})(\d{3})(\d{3})(\d{4})(\d{2})$/, '$1.$2.$3/$4-$5')
}

const relative = new Intl.RelativeTimeFormat('pt-BR', { numeric: 'auto' })
/** "há 3 dias", "amanhã" */
export function formatRelative(iso: string, now = Date.now()) {
  const minutes = Math.round((new Date(iso).getTime() - now) / 60_000)
  if (Math.abs(minutes) < 60) return relative.format(minutes, 'minute')
  const hours = Math.round(minutes / 60)
  if (Math.abs(hours) < 24) return relative.format(hours, 'hour')
  return relative.format(Math.round(hours / 24), 'day')
}
