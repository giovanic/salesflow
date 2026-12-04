import { screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { LoginPage } from './LoginPage'
import { buildMe, mockFetch, renderWithApp } from '@/test/utils'

afterEach(() => vi.unstubAllGlobals())

const routes = [
  { path: '/entrar', element: <LoginPage /> },
  { path: '/', element: <p>Dashboard</p> },
  { path: '/configuracoes/membros', element: <p>Membros</p> },
]

describe('LoginPage', () => {
  it('valida os campos antes de chamar a API', async () => {
    const { calls } = mockFetch({})
    renderWithApp(routes, { path: '/entrar' })

    await userEvent.click(screen.getByRole('button', { name: 'Entrar' }))

    expect(await screen.findByText('Informe o e-mail')).toBeInTheDocument()
    expect(screen.getByText('Informe a senha')).toBeInTheDocument()
    expect(calls).toHaveLength(0)
  })

  it('mostra a mensagem do servidor quando as credenciais são inválidas', async () => {
    mockFetch({
      'POST /api/v1/auth/sign_in': { status: 401, body: { error: { code: 'unauthenticated', message: 'E-mail ou senha inválidos' } } },
    })
    renderWithApp(routes, { path: '/entrar' })

    await userEvent.type(screen.getByLabelText('E-mail'), 'ana@exemplo.com.br')
    await userEvent.type(screen.getByLabelText('Senha'), 'senha-errada-1')
    await userEvent.click(screen.getByRole('button', { name: 'Entrar' }))

    expect(await screen.findByRole('alert')).toHaveTextContent('E-mail ou senha inválidos')
  })

  it('entra e volta para a página pedida em ?next=', async () => {
    const { calls } = mockFetch({ 'POST /api/v1/auth/sign_in': { status: 200, body: { data: buildMe() } } })
    const { router } = renderWithApp(routes, { path: '/entrar?next=%2Fconfiguracoes%2Fmembros' })

    await userEvent.type(screen.getByLabelText('E-mail'), 'ana@exemplo.com.br')
    await userEvent.type(screen.getByLabelText('Senha'), 'senha-segura-123')
    await userEvent.click(screen.getByRole('button', { name: 'Entrar' }))

    await waitFor(() => expect(router.state.location.pathname).toBe('/configuracoes/membros'))
    expect(calls[0].body).toEqual({ email: 'ana@exemplo.com.br', password: 'senha-segura-123' })
  })
})
