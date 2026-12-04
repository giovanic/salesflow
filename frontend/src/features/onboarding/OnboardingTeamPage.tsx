import { useNavigate } from 'react-router'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { AuthLayout } from '@/components/layout/AuthLayout'
import { Button } from '@/components/ui'
import { api } from '@/lib/api'
import { meQueryKey, useSession } from '@/features/auth/session'
import { InviteForm } from '@/features/members/InviteForm'
import { useInvitations } from '@/features/members/api'

/** Passo 2 do onboarding: convidar a equipe (opcional) e concluir. */
export function OnboardingTeamPage() {
  const { organization, can } = useSession()
  const navigate = useNavigate()
  const queryClient = useQueryClient()
  const invitations = useInvitations(can('members.read'))
  const complete = useMutation({
    mutationFn: () => api.patch('/organization', { onboarding_completed: true }),
    onSuccess: async () => {
      await queryClient.invalidateQueries({ queryKey: meQueryKey })
      navigate('/', { replace: true })
    },
  })
  const invited = invitations.data?.data ?? []

  return (
    <AuthLayout title="Convide sua equipe" subtitle={`Traga SDRs, gestores e executivos para ${organization?.name ?? 'a organização'}.`}>
      <div className="mb-6 flex items-center gap-2" aria-label="Etapa 2 de 2">
        <span className="h-1.5 flex-1 rounded-full bg-brand-600" />
        <span className="h-1.5 flex-1 rounded-full bg-brand-600" />
      </div>
      {can('members.manage') && <InviteForm />}
      {invited.length > 0 && (
        <ul className="mt-4 divide-y divide-slate-100 rounded-lg ring-1 ring-slate-200">
          {invited.map((invitation) => (
            <li key={invitation.id} className="flex items-center justify-between px-3 py-2 text-sm">
              <span className="truncate">{invitation.email}</span>
              <span className="text-xs text-slate-500">{invitation.role.name}</span>
            </li>
          ))}
        </ul>
      )}
      <div className="mt-6 flex justify-between gap-3">
        <Button variant="ghost" onClick={() => complete.mutate()} disabled={complete.isPending}>Pular por agora</Button>
        <Button onClick={() => complete.mutate()} loading={complete.isPending}>Concluir</Button>
      </div>
    </AuthLayout>
  )
}
