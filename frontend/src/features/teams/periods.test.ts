import { goalPeriodStart, periodLabel, presetRange, shiftGoalPeriod } from './periods'

describe('periods', () => {
  const thursday = new Date(2026, 11, 3)

  it('semana de segunda a domingo', () => {
    expect(presetRange('week', thursday)).toEqual({ from: '2026-11-30', to: '2026-12-06' })
  })

  it('mês anterior atravessando o ano', () => {
    expect(presetRange('last_month', new Date(2026, 0, 15))).toEqual({ from: '2025-12-01', to: '2025-12-31' })
  })

  it('hoje, últimos 7 dias e mês atual', () => {
    expect(presetRange('today', thursday)).toEqual({ from: '2026-12-03', to: '2026-12-03' })
    expect(presetRange('last7', thursday)).toEqual({ from: '2026-11-27', to: '2026-12-03' })
    expect(presetRange('month', thursday)).toEqual({ from: '2026-12-01', to: '2026-12-31' })
  })

  it('início do período da meta e navegação', () => {
    expect(goalPeriodStart('week', thursday)).toBe('2026-11-30')
    expect(goalPeriodStart('month', thursday)).toBe('2026-12-01')
    expect(shiftGoalPeriod('week', '2026-11-30', 1)).toBe('2026-12-07')
    expect(shiftGoalPeriod('month', '2026-01-01', -1)).toBe('2025-12-01')
  })

  it('rótulo do período', () => {
    expect(periodLabel('month', '2026-12-01')).toBe('dezembro de 2026')
    expect(periodLabel('week', '2026-11-30')).toBe('30/11 a 06/12/2026')
  })
})
