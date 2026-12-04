import { useState } from 'react'
import { Plus, UsersRound } from 'lucide-react'
import { Alert, Badge, Button, Card, Dialog, EmptyState, PageHeader, PageLoader, Tabs } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { ApiError } from '@/lib/api'
import type { Team } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useDeleteTeam, useTeams } from './api'
import { GoalsTab } from './GoalsTab'
import { TeamFormDialog } from './TeamFormDialog'

const errorMessage = (error: unknown) => (error instanceof ApiError ? error.message : 'Erro inesperado. Tente novamente.')

type TabValue = 'teams' | 'goals'

export function TeamsPage() {
  const { can } = useSession()
  const canManage = can('teams.manage')
  const [tab, setTab] = useState<TabValue>('teams')
  const [editing, setEditing] = useState<Team | 'new' | null>(null)

  return (
    <div>
      <PageHeader
        title="Equipe SDR"
        description="Equipes, distribuição automática de leads e metas."
        actions={canManage && tab === 'teams' && (
          <Button onClick={() => setEditing('new')}><Plus className="size-4" aria-hidden="true" />Nova equipe</Button>
        )}
      />
      <Card>
        <Tabs label="Seções" value={tab} onChange={setTab} items={[{ value: 'teams', label: 'Equipes' }, { value: 'goals', label: 'Metas' }]} />
        {tab === 'teams' ? <TeamsTab canManage={canManage} onEdit={setEditing} /> : <GoalsTab />}
      </Card>
      {editing && <TeamFormDialog team={editing === 'new' ? null : editing} onClose={() => setEditing(null)} />}
    </div>
  )
}

function TeamsTab({ canManage, onEdit }: { canManage: boolean; onEdit: (team: Team) => void }) {
  const teams = useTeams()
  const [deleting, setDeleting] = useState<Team | null>(null)

  if (teams.isPending) return <PageLoader />
  if (teams.isError) return <div className="p-5"><Alert tone="error">{errorMessage(teams.error)}</Alert></div>
  if (teams.data.length === 0) {
    return (
      <EmptyState icon={UsersRound} title="Nenhuma equipe ainda"
        description="Organize os SDRs em equipes para distribuir leads automaticamente e acompanhar metas." />
    )
  }

  return (
    <>
      <ul className="divide-y divide-slate-100">
        {teams.data.map((team) => {
          const receiving = team.members.filter((member) => member.receives_leads && member.status === 'active').length
          return (
            <li key={team.id} className="px-5 py-4">
              <div className="flex flex-wrap items-start justify-between gap-3">
                <div>
                  <div className="flex flex-wrap items-center gap-2">
                    <h3 className="font-semibold text-slate-900">{team.name}</h3>
                    {team.default && <Badge tone="brand">Equipe padrão</Badge>}
                    {team.auto_assign && <Badge tone="success">Distribuição automática</Badge>}
                  </div>
                  <p className="mt-0.5 text-sm text-slate-500">
                    {team.manager ? `Gestor: ${team.manager.name}` : 'Sem gestor'} · {team.members.length}{' '}
                    {team.members.length === 1 ? 'pessoa' : 'pessoas'} · {receiving} recebendo leads
                  </p>
                  {team.description && <p className="mt-1 text-sm text-slate-600">{team.description}</p>}
                </div>
                {canManage && (
                  <div className="flex gap-1">
                    <Button size="sm" variant="ghost" aria-label={`Editar ${team.name}`} onClick={() => onEdit(team)}>Editar</Button>
                    <Button size="sm" variant="ghost" className="text-red-700" aria-label={`Excluir ${team.name}`} onClick={() => setDeleting(team)}>Excluir</Button>
                  </div>
                )}
              </div>
              {team.members.length > 0 && (
                <ul className="mt-3 flex flex-wrap gap-2">
                  {team.members.map((member) => (
                    <li key={member.user_id} className="rounded-full bg-slate-100 px-2.5 py-1 text-xs text-slate-700">
                      {member.name}
                      {!member.receives_leads && <span className="ml-1 text-slate-400">não recebe leads</span>}
                      {member.status === 'suspended' && <span className="ml-1 text-amber-700">suspenso</span>}
                    </li>
                  ))}
                </ul>
              )}
            </li>
          )
        })}
      </ul>
      {deleting && <DeleteTeamDialog team={deleting} onClose={() => setDeleting(null)} />}
    </>
  )
}

function DeleteTeamDialog({ team, onClose }: { team: Team; onClose: () => void }) {
  const remove = useDeleteTeam()
  const [error, setError] = useState<string | null>(null)

  const confirm = async () => {
    try {
      await remove.mutateAsync(team.id)
      toast.success('Equipe excluída')
      onClose()
    } catch (err) {
      setError(errorMessage(err))
    }
  }

  return (
    <Dialog open onClose={onClose} title={`Excluir ${team.name}?`}
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button variant="danger" loading={remove.isPending} onClick={confirm}>Excluir</Button></>}>
      <div className="space-y-3 text-sm text-slate-600">
        {error && <Alert tone="error">{error}</Alert>}
        <p>Os membros ficam sem equipe e as metas da equipe são apagadas.</p>
        {team.default && <p>Esta é a equipe padrão: a distribuição automática de leads será desligada.</p>}
      </div>
    </Dialog>
  )
}
