import { screen, waitFor, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { buildMe, mockFetch, renderPage } from '@/test/utils'
import type { Suppression } from '@/lib/types'
import { SuppressionsTab } from './SuppressionsTab'

const suppression: Suppression = {
  id: 's1', channel: 'email', address: 'ana@cliente.com.br', reason: 'unsubscribed', notes: null, created_by: null,
  created_at: '2026-12-07T10:00:00Z',
}

const page = { status: 200, body: { data: [suppression], meta: { pagination: { page: 1, per_page: 50, total: 1, total_pages: 1 } } } }

describe('SuppressionsTab', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('lista os descadastros e exige motivo para remover', async () => {
    const { calls } = mockFetch({
      'GET /api/v1/suppressions?page=1&per_page=50': page,
      'DELETE /api/v1/suppressions/s1?reason=Pediu+para+voltar+a+receber': { status: 204 },
    })
    renderPage(<SuppressionsTab />, { me: buildMe({}, ['privacy.manage']), path: '/configuracoes/privacidade' })
    const user = userEvent.setup()

    expect(await screen.findByText('ana@cliente.com.br')).toBeInTheDocument()
    expect(screen.getByText('Descadastro pelo link')).toBeInTheDocument()

    await user.click(screen.getByRole('button', { name: 'Remover ana@cliente.com.br' }))
    const dialog = await screen.findByRole('dialog')
    await user.click(within(dialog).getByRole('button', { name: 'Remover' }))
    expect(within(dialog).getByText('Informe o motivo da remoção.')).toBeInTheDocument()
    expect(calls.some((call) => call.method === 'DELETE')).toBe(false)

    await user.type(within(dialog).getByLabelText('Motivo'), 'Pediu para voltar a receber')
    await user.click(within(dialog).getByRole('button', { name: 'Remover' }))
    await waitFor(() => expect(calls.some((call) => call.method === 'DELETE')).toBe(true))
  })

  it('bloqueio de titular anonimizado aparece sem endereço e não pode ser removido', async () => {
    mockFetch({
      'GET /api/v1/suppressions?page=1&per_page=50': { ...page, body: { ...page.body, data: [{ ...suppression, address: null, anonymized: true, reason: 'erasure' }] } },
    })
    renderPage(<SuppressionsTab />, { me: buildMe({}, ['privacy.manage']), path: '/configuracoes/privacidade' })
    expect(await screen.findByText('Endereço removido (titular anonimizado)')).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: /^Remover/ })).not.toBeInTheDocument()
  })

  it('adiciona um endereço manualmente', async () => {
    const { calls } = mockFetch({
      'GET /api/v1/suppressions?page=1&per_page=50': page,
      'POST /api/v1/suppressions': { status: 201, body: { data: { ...suppression, id: 's2', address: 'bia@x.com', reason: 'manual' } } },
    })
    renderPage(<SuppressionsTab />, { me: buildMe({}, ['privacy.manage']), path: '/configuracoes/privacidade' })
    const user = userEvent.setup()

    await user.type(await screen.findByLabelText('Endereço'), 'bia@x.com')
    await user.click(screen.getByRole('button', { name: 'Adicionar' }))

    await waitFor(() => expect(calls.find((call) => call.method === 'POST')?.body).toEqual({ channel: 'email', address: 'bia@x.com', notes: null }))
  })
})
