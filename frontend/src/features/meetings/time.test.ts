import { dayHeading, isoToZonedInput, zonedDay, zonedInputToIso, zonedTime } from './time'

const tz = 'America/Sao_Paulo'

describe('horários no fuso da organização', () => {
  it('23:30 de 30/11 em São Paulo ainda é 30/11, mesmo já sendo 01/12 em UTC', () => {
    expect(zonedDay('2026-12-01T02:30:00Z', tz)).toBe('2026-11-30')
    expect(zonedTime('2026-12-01T02:30:00Z', tz)).toBe('23:30')
  })

  it('converte o campo de data e hora nos dois sentidos', () => {
    expect(zonedInputToIso('2026-12-04T14:30', tz)).toBe('2026-12-04T17:30:00.000Z')
    expect(isoToZonedInput('2026-12-04T17:30:00Z', tz)).toBe('2026-12-04T14:30')
    expect(zonedInputToIso('2026-12-04T14:30', 'Asia/Tokyo')).toBe('2026-12-04T05:30:00.000Z')
  })

  it('chama os dias de hoje e amanhã pelo nome', () => {
    expect(dayHeading('2026-12-04', '2026-12-04')).toBe('Hoje')
    expect(dayHeading('2026-12-05', '2026-12-04')).toBe('Amanhã')
    expect(dayHeading('2026-12-10', '2026-12-04')).toBe('Quinta-feira, 10 de dezembro')
  })
})
