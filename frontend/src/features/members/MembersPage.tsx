import { useState } from 'react'
import { MailPlus, Users } from 'lucide-react'
import { Alert, Badge, Button, Card, CardHeader, Dialog, EmptyState, PageLoader, SelectField, Table, Td, Th } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { ApiError } from '@/lib/api'
import { formatDate } from '@/lib/format'
import type { Membership } from '@/lib/types'
import { toast } from '@/stores/toast'
import { InviteForm } from './InviteForm'
import {
  useInvitations, useMemberships, useRemoveMembership, useResendInvitation, useRevokeInvitation, useRoles, useUpdateMembership,
} from './api'

const errorMessage = (error: unknown) => (error instanceof ApiError ? error.message : 'Erro inesperado. Tente novamente.')

export function MembersPage() {
  const { can, membership: me } = useSession()
  const canManage = can('members.manage')
  const [page, setPage] = useState(1)
  const [inviteOpen, setInviteOpen] = useState(false)
  const [editing, setEditing] = useState<Membership | null>(null)
  const memberships = useMemberships(page)
  const invitations = useInvitations()
  const resend = useResendInvitation()
  const revoke = useRevokeInvitation()
  const pagination = memberships.data?.meta.pagination

  const run = async (action: Promise<unknown>, success: string) => {
    try {
      await action
      toast.success(success)
    } catch (error) {
      toast.error(errorMessage(error))
    }
  }

  return (
    <div className="space-y-6">
      <Card>
        <CardHeader
          title="Membros"
          description="Pessoas com acesso a esta organização."
          actions={canManage && <Button size="sm" onClick={() => setInviteOpen(true)}><MailPlus className="size-4" aria-hidden="true" />Convidar</Button>}
        />
        {memberships.isPending ? (
          <PageLoader />
        ) : memberships.isError ? (
          <div className="p-5"><Alert tone="error">{errorMessage(memberships.error)}</Alert></div>
        ) : (
          <>
            <Table>
              <thead className="bg-slate-50">
                <tr><Th>Nome</Th><Th>Função</Th><Th>Status</Th><Th>Desde</Th>{canManage && <Th className="text-right">Ações</Th>}</tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {memberships.data.data.map((member) => (
                  <tr key={member.id}>
                    <Td>
                      <p className="font-medium text-slate-900">{member.user.name}{member.id === me?.id && <span className="ml-1 text-xs text-slate-400">(você)</span>}</p>
                      <p className="text-xs text-slate-500">{member.user.email}</p>
                    </Td>
                    <Td><Badge tone={member.role.key === 'owner' ? 'brand' : 'neutral'}>{member.role.name}</Badge></Td>
                    <Td><Badge tone={member.status === 'active' ? 'success' : 'warning'}>{member.status === 'active' ? 'Ativo' : 'Suspenso'}</Badge></Td>
                    <Td>{formatDate(member.created_at)}</Td>
                    {canManage && (
                      <Td className="text-right">
                        {member.id !== me?.id && <Button size="sm" variant="ghost" onClick={() => setEditing(member)}>Gerenciar</Button>}
                      </Td>
                    )}
                  </tr>
                ))}
              </tbody>
            </Table>
            {pagination && pagination.total_pages > 1 && (
              <div className="flex items-center justify-between border-t border-slate-200 px-5 py-3 text-sm text-slate-500">
                <span>Página {pagination.page} de {pagination.total_pages} · {pagination.total} membros</span>
                <div className="flex gap-2">
                  <Button size="sm" variant="secondary" disabled={page <= 1} onClick={() => setPage(page - 1)}>Anterior</Button>
                  <Button size="sm" variant="secondary" disabled={page >= pagination.total_pages} onClick={() => setPage(page + 1)}>Próxima</Button>
                </div>
              </div>
            )}
          </>
        )}
      </Card>

      <Card>
        <CardHeader title="Convites pendentes" description="Válidos por 7 dias. Reenviar gera um link novo e invalida o anterior." />
        {invitations.isPending ? (
          <PageLoader />
        ) : (invitations.data?.data.length ?? 0) === 0 ? (
          <EmptyState icon={Users} title="Nenhum convite pendente" description={canManage ? 'Convide SDRs, gestores e executivos para colaborar.' : undefined} />
        ) : (
          <Table>
            <thead className="bg-slate-50"><tr><Th>E-mail</Th><Th>Função</Th><Th>Expira em</Th>{canManage && <Th className="text-right">Ações</Th>}</tr></thead>
            <tbody className="divide-y divide-slate-100">
              {invitations.data?.data.map((invitation) => (
                <tr key={invitation.id}>
                  <Td>{invitation.email}</Td>
                  <Td>{invitation.role.name}</Td>
                  <Td>{formatDate(invitation.expires_at)}</Td>
                  {canManage && (
                    <Td className="space-x-1 text-right">
                      <Button size="sm" variant="ghost" onClick={() => run(resend.mutateAsync(invitation.id), 'Convite reenviado')}>Reenviar</Button>
                      <Button size="sm" variant="ghost" className="text-red-700" onClick={() => run(revoke.mutateAsync(invitation.id), 'Convite revogado')}>Revogar</Button>
                    </Td>
                  )}
                </tr>
              ))}
            </tbody>
          </Table>
        )}
      </Card>

      <Dialog open={inviteOpen} onClose={() => setInviteOpen(false)} title="Convidar pessoa" description="A pessoa recebe um e-mail com o link de acesso.">
        <InviteForm onInvited={() => setInviteOpen(false)} />
      </Dialog>
      {editing && <ManageMemberDialog member={editing} onClose={() => setEditing(null)} />}
    </div>
  )
}

function ManageMemberDialog({ member, onClose }: { member: Membership; onClose: () => void }) {
  const roles = useRoles()
  const update = useUpdateMembership()
  const remove = useRemoveMembership()
  const [roleId, setRoleId] = useState(member.role.id)
  const [confirmRemove, setConfirmRemove] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const act = async (action: () => Promise<unknown>, success: string) => {
    setError(null)
    try {
      await action()
      toast.success(success)
      onClose()
    } catch (err) {
      setError(errorMessage(err))
    }
  }

  const suspended = member.status === 'suspended'

  return (
    <Dialog
      open
      onClose={onClose}
      title={member.user.name}
      description={member.user.email}
      footer={
        confirmRemove ? (
          <>
            <Button variant="secondary" onClick={() => setConfirmRemove(false)}>Cancelar</Button>
            <Button variant="danger" loading={remove.isPending} onClick={() => act(() => remove.mutateAsync(member.id), 'Membro removido')}>Confirmar remoção</Button>
          </>
        ) : (
          <>
            <Button variant="ghost" className="mr-auto text-red-700" onClick={() => setConfirmRemove(true)}>Remover</Button>
            <Button variant="secondary" disabled={update.isPending} onClick={() => act(() => update.mutateAsync({ id: member.id, status: suspended ? 'active' : 'suspended' }), suspended ? 'Acesso reativado' : 'Acesso suspenso')}>
              {suspended ? 'Reativar' : 'Suspender'}
            </Button>
            <Button disabled={roleId === member.role.id} loading={update.isPending} onClick={() => act(() => update.mutateAsync({ id: member.id, role_id: roleId }), 'Função atualizada')}>Salvar função</Button>
          </>
        )
      }
    >
      <div className="space-y-3">
        {error && <Alert tone="error">{error}</Alert>}
        {confirmRemove ? (
          <Alert tone="error" title="Remover acesso?">A pessoa perde o acesso a esta organização imediatamente. A conta dela continua existindo.</Alert>
        ) : (
          <SelectField label="Função" value={roleId} onChange={(event) => setRoleId(event.target.value)} options={(roles.data ?? []).map((role) => ({ value: role.id, label: role.name }))} />
        )}
      </div>
    </Dialog>
  )
}
