import { screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { buildMe, mockFetch, renderPage } from '@/test/utils'
import type { Contact } from '@/lib/types'
import { ContactConsentCard } from './ContactConsentCard'

const contact = {
  id: 'c1', name: 'Ana', email: 'ana@x.com', phone: '(11) 98888-7777',
  consents: {
    email: { channel: 'email', status: 'opted_in', source: 'Formulário do site', recorded_at: '2026-12-01T10:00:00Z', recorded_by: null },
    whatsapp: null,
    phone: null,
  },
  suppressed: { email: false, whatsapp: false, phone: true },
} as unknown as Contact

describe('ContactConsentCard', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('mostra a situação por canal e registra o consentimento do WhatsApp', async () => {
    const { calls } = mockFetch({
      'PUT /api/v1/contacts/c1/consents/whatsapp': { status: 200, body: { data: { channel: 'whatsapp', status: 'opted_in' } } },
    })
    renderPage(<ContactConsentCard contact={contact} canEdit />, { me: buildMe({}, ['contacts.manage']) })
    const user = userEvent.setup()

    expect(screen.getByText('Formulário do site', { exact: false })).toBeInTheDocument()
    expect(screen.getByText('Descadastrado')).toBeInTheDocument()

    await user.selectOptions(screen.getByLabelText('Consentimento de WhatsApp'), 'opted_in')

    await waitFor(() => expect(calls.find((call) => call.method === 'PUT')?.body).toEqual({ status: 'opted_in', source: 'Registro manual' }))
  })
})
