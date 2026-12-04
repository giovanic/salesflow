import type { ReactNode } from 'react'
import { Navigate, Outlet, useLocation, useSearchParams } from 'react-router'
import { ShieldOff } from 'lucide-react'
import { Alert, Button, EmptyState, PageLoader } from '@/components/ui'
import { useMe, useSession } from '@/features/auth/session'
import { safeNext } from '@/lib/redirect'

function SessionError() {
  return (
    <div className="mx-auto mt-24 max-w-md px-4">
      <Alert tone="error" title="Não foi possível carregar sua sessão">
        Verifique sua conexão e tente novamente.
        <div className="mt-3">
          <Button size="sm" variant="secondary" onClick={() => window.location.reload()}>Tentar de novo</Button>
        </div>
      </Alert>
    </div>
  )
}

/** Login/cadastro: quem já tem sessão segue para o destino pedido em ?next= (ex.: aceitar convite). */
export function RequireGuest() {
  const { data: me, isPending, isError } = useMe()
  const [params] = useSearchParams()
  if (isPending) return <PageLoader />
  if (isError) return <SessionError />
  if (me) return <Navigate to={safeNext(params.get('next'))} replace />
  return <Outlet />
}

export function RequireAuth() {
  const { data: me, isPending, isError } = useMe()
  const location = useLocation()
  if (isPending) return <PageLoader />
  if (isError) return <SessionError />
  if (!me) {
    const next = `${location.pathname}${location.search}`
    return <Navigate to={`/entrar${next !== '/' ? `?next=${encodeURIComponent(next)}` : ''}`} replace />
  }
  return <Outlet />
}

/** Rotas internas exigem organização ativa; sem nenhuma, o usuário vai para o onboarding. */
export function RequireOrganization() {
  const { me } = useSession()
  if (!me) return null
  if (!me.current_organization) {
    return <Navigate to={me.organizations.length > 0 ? '/organizacoes' : '/onboarding'} replace />
  }
  return <Outlet />
}

/** Esconde a tela de quem não tem a permissão. A autorização de verdade é sempre no backend. */
export function RequirePermission({ permission, children }: { permission: string | string[]; children: ReactNode }) {
  const { canAny } = useSession()
  if (!canAny([permission].flat())) return <Forbidden />
  return <>{children}</>
}

export function Forbidden() {
  return (
    <EmptyState
      icon={ShieldOff}
      title="Acesso restrito"
      description="Sua função nesta organização não permite ver esta área. Fale com um administrador se precisar de acesso."
    />
  )
}
