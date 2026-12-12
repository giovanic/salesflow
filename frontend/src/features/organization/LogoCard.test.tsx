import { screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { buildMe, mockFetch, renderWithApp } from '@/test/utils'
import { fitLogo } from './logo'
import { OrganizationSettingsPage } from './OrganizationSettingsPage'

const base = buildMe({}, ['organization.manage'])
const withLogo = { ...base, current_organization: { ...base.current_organization!, logo_version: 'b1' } }
const renderPage = (me = base) =>
  renderWithApp([{ path: '/configuracoes/organizacao', element: <OrganizationSettingsPage /> }], { me, path: '/configuracoes/organizacao' })

describe('Logo da empresa', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('reduz o logo sem deformar e nunca aumenta', () => {
    expect(fitLogo(3200, 400)).toEqual({ width: 320, height: 40 })
    expect(fitLogo(1000, 1000)).toEqual({ width: 88, height: 88 })
    expect(fitLogo(50, 20)).toEqual({ width: 50, height: 20 })
  })

  it('avisa quando o arquivo escolhido não é uma imagem, sem enviar nada', async () => {
    vi.stubGlobal('createImageBitmap', () => Promise.reject(new Error('inválida')))
    const { calls } = mockFetch({})
    renderPage()

    await userEvent.upload(await screen.findByLabelText('Enviar logo'), new File(['x'], 'logo.png', { type: 'image/png' }))
    expect(await screen.findByText(/Não foi possível ler a imagem/)).toBeInTheDocument()
    expect(calls.filter((call) => call.method === 'POST')).toHaveLength(0)
  })

  it('mostra o logo atual e permite remover', async () => {
    const { calls } = mockFetch({ 'DELETE /api/v1/organization/logo': { status: 200, body: { data: base.current_organization } } })
    renderPage(withLogo)

    expect(await screen.findByAltText('Logo de Acme')).toHaveAttribute('src', '/api/v1/organization/logo?v=b1')
    await userEvent.click(screen.getByRole('button', { name: 'Remover logo' }))
    await waitFor(() => expect(calls.some((call) => call.method === 'DELETE')).toBe(true))
  })

  it('sem a permissão, só mostra', async () => {
    mockFetch({})
    renderPage({ ...withLogo, membership: buildMe({}, []).membership })
    expect(await screen.findByAltText('Logo de Acme')).toBeInTheDocument()
    expect(screen.queryByLabelText('Trocar logo')).not.toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'Remover logo' })).not.toBeInTheDocument()
  })
})
