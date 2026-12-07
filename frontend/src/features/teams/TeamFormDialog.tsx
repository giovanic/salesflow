import { useState } from 'react'
import { Alert, Button, Dialog, InputField, SelectField, TextareaField } from '@/components/ui'
import { useActiveMembers } from '@/features/crm/api'
import { ApiError } from '@/lib/api'
import type { Team } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useSaveTeam, useTeams } from './api'

const errorMessage = (error: unknown) => (error instanceof ApiError ? error.message : 'Erro inesperado. Tente novamente.')

/** Criar ou editar equipe. Cada pessoa só pode estar numa equipe: quem já está em outra fica desabilitado. */
export function TeamFormDialog({ team, onClose }: { team: Team | null; onClose: () => void }) {
  const save = useSaveTeam()
  const members = useActiveMembers()
  const teams = useTeams()
  const [name, setName] = useState(team?.name ?? '')
  const [description, setDescription] = useState(team?.description ?? '')
  const [managerId, setManagerId] = useState(team?.manager?.id ?? '')
  const [autoAssign, setAutoAssign] = useState(team?.auto_assign ?? false)
  const [isDefault, setIsDefault] = useState(team?.default ?? false)
  const [selected, setSelected] = useState<Record<string, boolean>>(
    () => Object.fromEntries((team?.members ?? []).map((member) => [member.user_id, member.receives_leads])),
  )
  const [error, setError] = useState<string | null>(null)

  const otherTeamOf = new Map(
    (teams.data ?? []).filter((other) => other.id !== team?.id)
      .flatMap((other) => other.members.map((member) => [member.user_id, other.name] as const)),
  )
  const people = members.data ?? []

  const toggle = (userId: string) =>
    setSelected((current) => {
      const next = { ...current }
      if (userId in next) delete next[userId]
      else next[userId] = true
      return next
    })

  const submit = async () => {
    setError(null)
    if (!name.trim()) return setError('Informe o nome da equipe.')
    try {
      await save.mutateAsync({
        id: team?.id, name: name.trim(), description: description.trim() || null, manager_id: managerId || null,
        auto_assign: autoAssign, default: isDefault,
        members: Object.entries(selected).map(([user_id, receives_leads]) => ({ user_id, receives_leads })),
      })
      toast.success(team ? 'Equipe atualizada' : 'Equipe criada')
      onClose()
    } catch (err) {
      setError(errorMessage(err))
    }
  }

  return (
    <Dialog open onClose={onClose} title={team ? `Editar ${team.name}` : 'Nova equipe'}
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button loading={save.isPending} onClick={submit}>Salvar</Button></>}>
      <div className="space-y-3">
        {error && <Alert tone="error">{error}</Alert>}
        <InputField label="Nome" value={name} onChange={(event) => setName(event.target.value)} maxLength={60} />
        <TextareaField label="Descrição" value={description} onChange={(event) => setDescription(event.target.value)} rows={2} maxLength={500} />
        <SelectField label="Gestor" placeholder="Sem gestor" value={managerId} onChange={(event) => setManagerId(event.target.value)}
          options={people.map((person) => ({ value: person.id, label: person.name }))} />

        <fieldset>
          <legend className="mb-1.5 text-sm font-medium text-slate-700">Membros</legend>
          <ul className="max-h-64 divide-y divide-slate-100 overflow-y-auto rounded-lg ring-1 ring-slate-200">
            {people.map((person) => {
              const otherTeam = otherTeamOf.get(person.id)
              const checked = person.id in selected
              return (
                <li key={person.id} className="flex items-center justify-between gap-3 px-3 py-2 text-sm">
                  <label className="flex items-center gap-2">
                    <input type="checkbox" checked={checked} disabled={Boolean(otherTeam)} onChange={() => toggle(person.id)} />
                    <span className={otherTeam ? 'text-slate-400' : 'text-slate-800'}>{person.name}</span>
                    {otherTeam && <span className="text-xs text-slate-400">em {otherTeam}</span>}
                  </label>
                  {checked && (
                    <label className="flex items-center gap-1.5 text-xs text-slate-500">
                      <input type="checkbox" checked={selected[person.id]}
                        onChange={(event) => setSelected({ ...selected, [person.id]: event.target.checked })} />
                      recebe leads
                    </label>
                  )}
                </li>
              )
            })}
          </ul>
        </fieldset>

        <label className="flex items-start gap-2 text-sm">
          <input type="checkbox" className="mt-0.5" checked={isDefault} onChange={(event) => setIsDefault(event.target.checked)} />
          <span><span className="font-medium text-slate-800">Equipe padrão</span><br />
            <span className="text-slate-500">Recebe os leads sem responsável quando a distribuição automática está ligada.</span></span>
        </label>
        <label className="flex items-start gap-2 text-sm">
          <input type="checkbox" className="mt-0.5" checked={autoAssign} onChange={(event) => setAutoAssign(event.target.checked)} />
          <span><span className="font-medium text-slate-800">Distribuição automática</span><br />
            <span className="text-slate-500">Reparte os leads em rodízio entre quem recebe leads.</span></span>
        </label>
      </div>
    </Dialog>
  )
}
