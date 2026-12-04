import { Building2 } from 'lucide-react'
import { Navigate, useNavigate } from 'react-router'
import { AuthLayout } from '@/components/layout/AuthLayout'
import { Button } from '@/components/ui'
import { useSession, useSwitchOrganization } from '@/features/auth/session'

/** Usuário com organizações mas nenhuma ativa (ex.: removido da última que usava). */
export function OrganizationPickerPage() {
  const { me } = useSession()
  const switchOrganization = useSwitchOrganization()
  const navigate = useNavigate()
  if (!me) return null
  if (me.organizations.length === 0) return <Navigate to="/onboarding" replace />

  return (
    <AuthLayout title="Escolha uma organização" subtitle="Você participa de mais de uma empresa no SalesFlow.">
      <ul className="space-y-2">
        {me.organizations.map((organization) => (
          <li key={organization.id}>
            <button
              type="button"
              disabled={switchOrganization.isPending}
              onClick={() => switchOrganization.mutate(organization.id, { onSuccess: () => navigate('/', { replace: true }) })}
              className="flex w-full items-center gap-3 rounded-lg px-4 py-3 text-left ring-1 ring-slate-200 hover:bg-slate-50"
            >
              <Building2 className="size-5 text-slate-400" aria-hidden="true" />
              <span className="flex-1 font-medium">{organization.name}</span>
              <span className="text-xs text-slate-500">{organization.role.name}</span>
            </button>
          </li>
        ))}
      </ul>
      <Button variant="ghost" className="mt-4 w-full" onClick={() => navigate('/onboarding?nova=1')}>Criar nova organização</Button>
    </AuthLayout>
  )
}
