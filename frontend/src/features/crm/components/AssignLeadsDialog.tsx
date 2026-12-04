import { useState } from 'react'
import { Alert, Button, Dialog, SelectField } from '@/components/ui'
import { useTeams } from '@/features/teams/api'
import { ApiError } from '@/lib/api'
import { toast } from '@/stores/toast'
import { useActiveMembers, useAssignLeads } from '../api'

type Mode = 'person' | 'team'

/** Distribuição em lote: os leads selecionados vão para uma pessoa ou são repartidos numa equipe (rodízio). */
export function AssignLeadsDialog({ leadIds, onClose, onDone }: { leadIds: string[]; onClose: () => void; onDone: () => void }) {
  const assign = useAssignLeads()
  const members = useActiveMembers()
  const teams = useTeams()
  const [mode, setMode] = useState<Mode>('person')
  const [ownerId, setOwnerId] = useState('')
  const [teamId, setTeamId] = useState('')
  const [error, setError] = useState<string | null>(null)

  const team = teams.data?.find((item) => item.id === teamId)
  const eligible = team?.members.filter((member) => member.receives_leads && member.status === 'active').length ?? 0
  const count = leadIds.length
  const ready = mode === 'person' ? Boolean(ownerId) : Boolean(team) && eligible > 0

  const submit = async () => {
    setError(null)
    try {
      const result = await assign.mutateAsync({ lead_ids: leadIds, ...(mode === 'person' ? { owner_id: ownerId } : { team_id: teamId }) })
      const summary = result.by_owner.map((item) => `${item.name}: ${item.count}`).join(' · ')
      toast.success(`${result.assigned} ${result.assigned === 1 ? 'lead distribuído' : 'leads distribuídos'}${summary ? ` (${summary})` : ''}`)
      onDone()
      onClose()
    } catch (err) {
      setError(err instanceof ApiError ? err.message : 'Erro inesperado. Tente novamente.')
    }
  }

  return (
    <Dialog open onClose={onClose} title={`Distribuir ${count} ${count === 1 ? 'lead' : 'leads'}`}
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button disabled={!ready} loading={assign.isPending} onClick={submit}>Distribuir</Button></>}>
      <div className="space-y-3">
        {error && <Alert tone="error">{error}</Alert>}
        <fieldset className="flex gap-4 text-sm">
          <legend className="sr-only">Destino</legend>
          <label className="flex items-center gap-2">
            <input type="radio" name="assign-mode" checked={mode === 'person'} onChange={() => setMode('person')} />
            Uma pessoa
          </label>
          <label className="flex items-center gap-2">
            <input type="radio" name="assign-mode" checked={mode === 'team'} onChange={() => setMode('team')} />
            Repartir entre a equipe
          </label>
        </fieldset>

        {mode === 'person' ? (
          <SelectField label="Responsável" placeholder="Escolha a pessoa" value={ownerId} onChange={(event) => setOwnerId(event.target.value)}
            options={(members.data ?? []).map((member) => ({ value: member.id, label: member.name }))} />
        ) : (
          <>
            <SelectField label="Equipe" placeholder="Escolha a equipe" value={teamId} onChange={(event) => setTeamId(event.target.value)}
              options={(teams.data ?? []).map((item) => ({ value: item.id, label: item.name }))} />
            {team && (eligible > 0 ? (
              <p className="text-sm text-slate-600">{splitPreview(count, eligible)}</p>
            ) : (
              <Alert tone="info">Ninguém desta equipe está recebendo leads.</Alert>
            ))}
          </>
        )}
        <p className="text-xs text-slate-500">Cada troca de responsável fica no histórico do lead.</p>
      </div>
    </Dialog>
  )
}

/** "38 leads → 4 pessoas, 9 a 10 cada". */
function splitPreview(count: number, people: number) {
  const low = Math.floor(count / people)
  const high = Math.ceil(count / people)
  const each = low === high ? `${low} cada` : `${low} a ${high} cada`
  return `${count} ${count === 1 ? 'lead' : 'leads'} → ${people} ${people === 1 ? 'pessoa' : 'pessoas'}, ${each}`
}
