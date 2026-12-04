import { screen } from '@testing-library/react'
import { RequireAuth, RequireGuest, RequireOrganization, RequirePermission } from './guards'
import { buildMe, renderWithApp } from '@/test/utils'

describe('guardas de rota', () => {
  it('leva visitante ao login preservando o destino', () => {
    const { router } = renderWithApp(
      [
        { element: <RequireAuth />, children: [{ path: '/configuracoes', element: <p>Config</p> }] },
        { path: '/entrar', element: <p>Login</p> },
      ],
      { path: '/configuracoes' },
    )
    expect(screen.getByText('Login')).toBeInTheDocument()
    expect(router.state.location.search).toBe('?next=%2Fconfiguracoes')
  })

  it('quem já está logado sai do login para o destino de ?next=', () => {
    renderWithApp(
      [
        { element: <RequireGuest />, children: [{ path: '/cadastro', element: <p>Cadastro</p> }] },
        { path: '/convite/:token', element: <p>Convite</p> },
      ],
      { me: buildMe(), path: '/cadastro?next=%2Fconvite%2Fabc' },
    )
    expect(screen.getByText('Convite')).toBeInTheDocument()
  })

  it('usuário sem organização vai para o onboarding', () => {
    renderWithApp(
      [
        { element: <RequireOrganization />, children: [{ path: '/', element: <p>App</p> }] },
        { path: '/onboarding', element: <p>Onboarding</p> },
      ],
      { me: buildMe({ organizations: [], current_organization: null, membership: null }) },
    )
    expect(screen.getByText('Onboarding')).toBeInTheDocument()
  })

  it('bloqueia a tela sem a permissão', () => {
    renderWithApp(
      [{ path: '/', element: <RequirePermission permission="audit_logs.read"><p>Auditoria</p></RequirePermission> }],
      { me: buildMe({}, ['members.read']) },
    )
    expect(screen.queryByText('Auditoria')).not.toBeInTheDocument()
    expect(screen.getByText('Acesso restrito')).toBeInTheDocument()
  })
})
