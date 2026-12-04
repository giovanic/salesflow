import { useQuery } from '@tanstack/react-query'
import { Link, useNavigate, useParams } from 'react-router'
import { AuthLayout } from '@/components/layout/AuthLayout'
import { Alert, Button, PageLoader } from '@/components/ui'
import { api, ApiError } from '@/lib/api'
import { toast } from '@/stores/toast'
import { useAcceptInvitation, useSession, useSignOut } from './session'

type InvitationPreview = {
  email: string
  organization: { name: string }
  role: { name: string }
  expires_at: string
  account_exists: boolean
}

export function AcceptInvitationPage() {
  const { token = '' } = useParams()
  const { user } = useSession()
  const navigate = useNavigate()
  const accept = useAcceptInvitation()
  const signOut = useSignOut()
  const preview = useQuery({
    queryKey: ['invitation-token', token],
    queryFn: () => api.get<InvitationPreview>(`/invitation_tokens/${encodeURIComponent(token)}`),
    retry: false,
  })

  if (preview.isPending) return <PageLoader />

  if (preview.isError || !preview.data) {
    return (
      <AuthLayout title="Convite indisponível" footer={<Link to="/" className="font-medium text-brand-600 hover:underline">Ir para o SalesFlow</Link>}>
        <Alert tone="error">
          {preview.error instanceof ApiError ? preview.error.message : 'Não foi possível abrir o convite.'} Peça um novo convite a quem enviou.
        </Alert>
      </AuthLayout>
    )
  }

  const invitation = preview.data
  const here = `/convite/${token}`
  const wrongAccount = user && user.email !== invitation.email

  const onAccept = async () => {
    try {
      await accept.mutateAsync(token)
      toast.success(`Bem-vindo(a) a ${invitation.organization.name}!`)
      navigate('/', { replace: true })
    } catch (error) {
      toast.error(error instanceof ApiError ? error.message : 'Não foi possível aceitar o convite.')
    }
  }

  return (
    <AuthLayout
      title={`Convite para ${invitation.organization.name}`}
      subtitle={<>Você foi convidado(a) como <strong>{invitation.role.name}</strong>.</>}
    >
      <p className="mb-4 rounded-lg bg-slate-50 px-3 py-2 text-sm text-slate-600">
        Convite enviado para <strong>{invitation.email}</strong>
      </p>
      {!user && (
        <div className="space-y-2">
          {invitation.account_exists ? (
            <Button className="w-full" onClick={() => navigate(`/entrar?next=${encodeURIComponent(here)}`)}>Entrar para aceitar</Button>
          ) : (
            <Button className="w-full" onClick={() => navigate(`/cadastro?email=${encodeURIComponent(invitation.email)}&next=${encodeURIComponent(here)}`)}>
              Criar conta e aceitar
            </Button>
          )}
        </div>
      )}
      {wrongAccount && (
        <div className="space-y-3">
          <Alert tone="error">
            Você está conectado(a) como {user.email}. Saia e entre com {invitation.email} para aceitar.
          </Alert>
          <Button variant="secondary" className="w-full" onClick={() => signOut.mutate()}>Sair desta conta</Button>
        </div>
      )}
      {user && !wrongAccount && (
        <Button className="w-full" loading={accept.isPending} onClick={onAccept}>Aceitar convite</Button>
      )}
    </AuthLayout>
  )
}
