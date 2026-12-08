import { screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { buildMe, mockFetch, renderPage } from '@/test/utils'
import { AiSettingsPage } from './AiSettingsPage'
import type { AiSettings } from './types'

const settings = (overrides: Partial<AiSettings> = {}): AiSettings => ({
  enabled: false, enabled_at: null, enabled_by: null, monthly_credit_limit: 3000, monthly_credit_max: 10000,
  user_daily_limit: 100, provider: 'sandbox', model: 'sandbox', ...overrides,
})
const usage = { month: '2026-12', credits_used: 0, credits_reserved: 0, credit_limit: 3000, by_feature: [], by_user: [], me: null }
const me = buildMe({}, ['organization.manage'])

describe('AiSettingsPage', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('ligar a IA exige marcar o aceite antes de salvar', async () => {
    const { calls } = mockFetch({
      'GET /api/v1/ai_settings': { status: 200, body: { data: settings() } },
      'GET /api/v1/ai_usage': { status: 200, body: { data: usage } },
      'PATCH /api/v1/ai_settings': { status: 200, body: { data: settings({ enabled: true }) } },
    })
    renderPage(<AiSettingsPage />, { me })
    const user = userEvent.setup()

    await user.click(await screen.findByLabelText('Ligar o AI Copilot'))
    expect(screen.getByText(/Anthropic \(EUA\)/)).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Salvar' })).toBeDisabled()

    await user.click(screen.getByLabelText(/Li e aceito/))
    await user.click(screen.getByRole('button', { name: 'Salvar' }))

    await waitFor(() => expect(calls.find((call) => call.method === 'PATCH')?.body)
      .toEqual({ enabled: true, accept_terms: true, monthly_credit_limit: 3000, user_daily_limit: 100 }))
  })

  it('limite acima do teto mostra o erro do backend', async () => {
    mockFetch({
      'GET /api/v1/ai_settings': { status: 200, body: { data: settings({ enabled: true }) } },
      'GET /api/v1/ai_usage': { status: 200, body: { data: usage } },
      'PATCH /api/v1/ai_settings': {
        status: 422,
        body: { error: { code: 'validation_failed', message: 'Limite mensal deve ficar entre 1 e 10000 créditos', details: {} } },
      },
    })
    renderPage(<AiSettingsPage />, { me })
    const user = userEvent.setup()

    const limit = await screen.findByLabelText('Limite mensal (créditos)')
    await user.clear(limit)
    await user.type(limit, '20000')
    await user.click(screen.getByRole('button', { name: 'Salvar' }))

    expect(await screen.findByRole('alert')).toHaveTextContent('Limite mensal deve ficar entre 1 e 10000 créditos')
  })
})
