import { screen, waitFor, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import type { PrivacyRequest } from '@/lib/types'
import { buildPrivacyMatch, buildPrivacyRequest } from '@/test/privacy'
import { buildMe, mockFetch, renderWithApp } from '@/test/utils'
import { PrivacyRequestPage } from './PrivacyRequestPage'

const verified = { identity_verified_at: '2026-12-02T12:00:00Z', identity_verified_by: { id: 'u1', name: 'Ana Souza' } }
const selected = { ...verified, contact_ids: ['c1'], contacts: [{ id: 'c1', name: 'Ana Titular', anonymized: false }] }

function render(request: PrivacyRequest, responses: Parameters<typeof mockFetch>[0] = {}) {
  const mock = mockFetch({
    'GET /api/v1/privacy_requests/p1': { status: 200, body: { data: request } },
    'GET /api/v1/privacy_requests/p1/matches': { status: 200, body: { data: { contacts: [buildPrivacyMatch()], suppressions_count: 0 } } },
    ...responses,
  })
  renderWithApp([{ path: '/configuracoes/privacidade/solicitacoes/:id', element: <PrivacyRequestPage /> }],
    { me: buildMe({}, ['privacy.manage']), path: '/configuracoes/privacidade/solicitacoes/p1' })
  return { ...mock, user: userEvent.setup() }
}

describe('PrivacyRequestPage', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('antes da identidade, não procura contatos nem deixa concluir', async () => {
    const { calls } = render(buildPrivacyRequest())
    expect(await screen.findByRole('button', { name: 'Marcar identidade conferida' })).toBeEnabled()
    expect(screen.getByLabelText('Resposta enviada')).toBeDisabled()
    expect(screen.getByRole('button', { name: 'Concluir' })).toBeDisabled()
    expect(screen.getByRole('button', { name: 'Rejeitar' })).toBeEnabled()
    expect(calls.some((call) => call.url.endsWith('/matches'))).toBe(false)
  })

  it('salva os contatos marcados', async () => {
    const { calls, user } = render(buildPrivacyRequest(verified), {
      'PUT /api/v1/privacy_requests/p1/contacts': { status: 200, body: { data: buildPrivacyRequest(selected) } },
    })
    const save = await screen.findByRole('button', { name: 'Salvar seleção' })
    expect(save).toBeDisabled()
    await user.click(screen.getByRole('checkbox', { name: /Ana Titular/ }))
    await user.click(save)
    await waitFor(() => expect(calls.find((call) => call.method === 'PUT')?.body).toEqual({ contact_ids: ['c1'] }))
  })

  it('só anonimiza depois de digitar o nome', async () => {
    const { calls, user } = render(buildPrivacyRequest(selected), {
      'POST /api/v1/privacy_requests/p1/anonymize': { status: 200, body: { data: { contacts: 1 } } },
    })
    await user.click(await screen.findByRole('button', { name: 'Anonimizar Ana Titular' }))
    const dialog = await screen.findByRole('dialog')
    const confirm = within(dialog).getByRole('button', { name: 'Anonimizar' })
    expect(confirm).toBeDisabled()
    await user.type(within(dialog).getByLabelText('Digite "Ana Titular" para confirmar'), 'ana titula')
    expect(confirm).toBeDisabled()
    await user.type(within(dialog).getByLabelText('Digite "Ana Titular" para confirmar'), 'r')
    await user.click(confirm)
    await waitFor(() => expect(calls.find((call) => call.method === 'POST')?.body).toEqual({ confirmation: 'ana titular' }))
    await waitFor(() => expect(screen.queryByRole('dialog')).not.toBeInTheDocument())
  })

  it('oferece o relatório nos dois formatos quando pronto', async () => {
    render(buildPrivacyRequest({ ...selected, kind: 'access', report_available: true, report_expires_at: '2026-12-18T12:00:00Z' }))
    expect(await screen.findByRole('link', { name: 'Baixar para leitura (HTML)' }))
      .toHaveAttribute('href', '/api/v1/privacy_requests/p1/report_download?file=html')
    expect(screen.getByRole('link', { name: 'Baixar dados (JSON)' })).toHaveAttribute('href', '/api/v1/privacy_requests/p1/report_download?file=json')
  })

  it('fica esperando enquanto o relatório é gerado e volta se o pedido falha', async () => {
    const { user } = render(buildPrivacyRequest({ ...selected, kind: 'access' }), {
      'POST /api/v1/privacy_requests/p1/report': { status: 422, body: { error: { code: 'contacts_required', message: 'Marque os contatos do titular antes' } } },
    })
    await user.click(await screen.findByRole('button', { name: 'Gerar relatório' }))
    expect(await screen.findByText('Marque os contatos do titular antes')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Gerar relatório' })).toBeEnabled()
  })

  it('solicitação encerrada mostra a resposta, sem ações', async () => {
    render(buildPrivacyRequest({
      ...selected, status: 'completed', response: 'Dados apagados.', completed_at: '2026-12-05T12:00:00Z',
      contacts: [{ id: 'c1', name: 'Titular anonimizado', anonymized: true }],
    }))
    expect(await screen.findByText('Dados apagados.')).toBeInTheDocument()
    expect(screen.getByText('Os dados do titular foram anonimizados.')).toBeInTheDocument()
    expect(screen.queryByRole('button')).not.toBeInTheDocument()
  })
})
