// Reuniões são vistas e marcadas no fuso da organização, não no do navegador: quem viaja ou está em
// outro estado continua vendo "Hoje" e os horários como a equipe combinou.

const formatters = new Map<string, Intl.DateTimeFormat>()

function parts(date: Date, timeZone: string) {
  let formatter = formatters.get(timeZone)
  if (!formatter) {
    formatter = new Intl.DateTimeFormat('en-US', {
      timeZone, hourCycle: 'h23', year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', second: '2-digit',
    })
    formatters.set(timeZone, formatter)
  }
  const values = Object.fromEntries(formatter.formatToParts(date).map((part) => [part.type, part.value]))
  return { year: values.year, month: values.month, day: values.day, hour: values.hour, minute: values.minute, second: values.second }
}

/** Dia (AAAA-MM-DD) em que o instante cai no fuso. */
export function zonedDay(iso: string | Date, timeZone: string) {
  const p = parts(new Date(iso), timeZone)
  return `${p.year}-${p.month}-${p.day}`
}

/** Hora (HH:MM) do instante no fuso. */
export function zonedTime(iso: string, timeZone: string) {
  const p = parts(new Date(iso), timeZone)
  return `${p.hour}:${p.minute}`
}

/** Valor para `<input type="datetime-local">` no fuso. */
export function isoToZonedInput(iso: string, timeZone: string) {
  return `${zonedDay(iso, timeZone)}T${zonedTime(iso, timeZone)}`
}

/** Instante (ISO, UTC) de uma data e hora digitadas no fuso. */
export function zonedInputToIso(value: string, timeZone: string) {
  const [date, time] = value.split('T')
  const [year, month, day] = date.split('-').map(Number)
  const [hour, minute] = time.split(':').map(Number)
  const asUtc = Date.UTC(year, month - 1, day, hour, minute)
  // Diferença entre o relógio do fuso e o UTC nesse instante.
  const p = parts(new Date(asUtc), timeZone)
  const offset = Date.UTC(+p.year, +p.month - 1, +p.day, +p.hour, +p.minute, +p.second) - asUtc
  return new Date(asUtc - offset).toISOString()
}

const longDay = new Intl.DateTimeFormat('pt-BR', { weekday: 'long', day: 'numeric', month: 'long', timeZone: 'UTC' })

/** Título do grupo de um dia: "Hoje", "Amanhã" ou a data por extenso. */
export function dayHeading(day: string, today: string) {
  const tomorrow = new Date(`${today}T00:00:00Z`)
  tomorrow.setUTCDate(tomorrow.getUTCDate() + 1)
  if (day === today) return 'Hoje'
  if (day === tomorrow.toISOString().slice(0, 10)) return 'Amanhã'
  const text = longDay.format(new Date(`${day}T00:00:00Z`))
  return text.charAt(0).toUpperCase() + text.slice(1)
}
