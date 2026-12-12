import { screen, waitFor, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { buildPrivacyIncident, buildPrivacyRequest, buildRetentionSettings, pageOf } from '@/test/privacy'
import { buildMe, mockFetch, renderPage } from '@/test/utils'
import { IncidentsTab } from './IncidentsTab'
import { RequestsTab } from './RequestsTab'
import { RetentionTab } from './RetentionTab'

const options = { me: buildMe({}, ['privacy.manage']), path: '/configuracoes/privacidade' }

describe('Abas de privacidade', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('solicitações: lista e exige e-mail ou telefone no registro', async () => {
    const { calls, fetchMock } = mockFetch({})
    fetchMock.mockImplementation(async (url: string, init?: RequestInit) => {
      const method = init?.method ?? 'GET'
      calls.push({ method, url, body: init?.body ? JSON.parse(String(init.body)) : undefined })
      const body = method === 'POST' ? { data: buildPrivacyRequest({ id: 'p9' }) } : pageOf([buildPrivacyRequest({ overdue: true, due_on: '2020-01-01' })]).body
      return new Response(JSON.stringify(body), { status: 200, headers: { 'Content-Type': 'application/json' } })
    })
    renderPage(<RequestsTab />, options)
    const user = userEvent.setup()
    expect(await screen.findByText('Ana Titular')).toBeInTheDocument()
    expect(screen.getByText(/^Atrasada há/)).toBeInTheDocument()

    await user.click(screen.getByRole('button', { name: 'Nova solicitação' }))
    const dialog = await screen.findByRole('dialog')
    await user.type(within(dialog).getByLabelText(/Nome/), 'Bia Lima')
    await user.click(within(dialog).getByRole('button', { name: 'Registrar' }))
    expect(await within(dialog).findByText('Informe o e-mail ou o telefone do titular')).toBeInTheDocument()
    await user.type(within(dialog).getByLabelText(/E-mail/), 'bia@cliente.com.br')
    await user.click(within(dialog).getByRole('button', { name: 'Registrar' }))
    await waitFor(() => expect(calls.find((call) => call.method === 'POST')?.body).toMatchObject({ subject_name: 'Bia Lima', subject_email: 'bia@cliente.com.br', kind: 'access' }))
  })

  it('incidentes: mostra o prazo de comunicação e só pede as datas no risco relevante', async () => {
    const { calls } = mockFetch({
      'GET /api/v1/privacy_incidents?page=1': pageOf([buildPrivacyIncident()]),
      'POST /api/v1/privacy_incidents': { status: 201, body: { data: buildPrivacyIncident({ id: 'i2' }) } },
    })
    renderPage(<IncidentsTab />, options)
    const user = userEvent.setup()
    expect(await screen.findByText('Avisar até 14/12/2026')).toBeInTheDocument()

    await user.click(screen.getByRole('button', { name: 'Registrar incidente' }))
    const dialog = await screen.findByRole('dialog')
    expect(within(dialog).queryByLabelText('ANPD comunicada em')).not.toBeInTheDocument()
    await user.selectOptions(within(dialog).getByLabelText('Risco aos titulares'), 'relevant')
    expect(within(dialog).getByLabelText('ANPD comunicada em')).toBeInTheDocument()
    await user.type(within(dialog).getByLabelText('Título'), 'Notebook perdido')
    await user.type(within(dialog).getByLabelText('O que aconteceu'), 'Notebook sem senha.')
    await user.click(within(dialog).getByLabelText('Senhas e acessos'))
    await user.click(within(dialog).getByRole('button', { name: 'Salvar' }))
    await waitFor(() => expect(calls.find((call) => call.method === 'POST')?.body)
      .toMatchObject({ title: 'Notebook perdido', risk_level: 'relevant', data_categories: ['credentials'], anpd_notified_at: null }))
  })

  it('retenção: ligar a anonimização exige aceite e mostra a prévia do rascunho', async () => {
    const draft = 'GET /api/v1/retention_settings?ai_results_days=180&message_bodies_months=&inactive_contacts_months=24'
    const { calls } = mockFetch({
      'GET /api/v1/retention_settings': { status: 200, body: { data: buildRetentionSettings() } },
      'GET /api/v1/retention_settings?ai_results_days=180&message_bodies_months=&inactive_contacts_months=': { status: 200, body: { data: buildRetentionSettings() } },
      [draft]: { status: 200, body: { data: buildRetentionSettings({ preview: { ai_results: 3, message_bodies: 0, inactive_contacts: 128 } }) } },
      'PUT /api/v1/retention_settings': { status: 200, body: { data: buildRetentionSettings({ inactive_contacts_months: 24 }) } },
    })
    renderPage(<RetentionTab />, options)
    const user = userEvent.setup()
    await user.click(await screen.findByLabelText('Anonimizar contatos parados'))
    expect(await screen.findByText('Hoje, 128 contatos seriam anonimizados.')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Salvar' })).toBeDisabled()
    await user.click(screen.getByLabelText(/Entendi e quero anonimizar/))
    await user.click(screen.getByRole('button', { name: 'Salvar' }))
    await waitFor(() => expect(calls.find((call) => call.method === 'PUT')?.body)
      .toEqual({ ai_results_days: 180, message_bodies_months: null, inactive_contacts_months: 24, accept: true }))
  })

  it('retenção: prazo fora da faixa não salva', async () => {
    mockFetch({
      'GET /api/v1/retention_settings': { status: 200, body: { data: buildRetentionSettings() } },
      'GET /api/v1/retention_settings?ai_results_days=180&message_bodies_months=&inactive_contacts_months=': { status: 200, body: { data: buildRetentionSettings() } },
    })
    renderPage(<RetentionTab />, options)
    const user = userEvent.setup()
    const days = await screen.findByLabelText('Dias')
    await user.clear(days)
    await user.type(days, '5')
    expect(screen.getByRole('button', { name: 'Salvar' })).toBeDisabled()
  })
})
