import { useState, type FormEvent } from 'react'
import { Alert, Button, Dialog, InputField, SelectField, TextareaField } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { useActiveMembers } from '@/features/crm/api'
import { ApiError } from '@/lib/api'
import type { Meeting, PersonRef } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useSaveMeeting, type MeetingInput } from './api'
import { isoToZonedInput, zonedInputToIso } from './time'

const DEFAULT_TIMEZONE = 'America/Sao_Paulo'

/** Agendar (a partir da ficha do lead) ou reagendar/trocar o executivo de uma reunião. */
export function MeetingFormDialog({ meeting, lead, onClose }: { meeting?: Meeting; lead: PersonRef; onClose: () => void }) {
  const { organization } = useSession()
  const timeZone = organization?.timezone ?? DEFAULT_TIMEZONE
  const members = useActiveMembers()
  const save = useSaveMeeting()
  const [assignedTo, setAssignedTo] = useState(meeting?.assigned_to?.id ?? '')
  const [scheduledAt, setScheduledAt] = useState(meeting ? isoToZonedInput(meeting.scheduled_at, timeZone) : '')
  const [duration, setDuration] = useState(String(meeting?.duration_minutes ?? 30))
  const [location, setLocation] = useState(meeting?.location ?? '')
  const [notes, setNotes] = useState(meeting?.notes ?? '')
  const [error, setError] = useState<string | null>(null)

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    setError(null)
    if (!assignedTo) return setError('Escolha o executivo que vai conduzir a reunião.')
    if (!scheduledAt) return setError('Informe a data e a hora.')
    const input: MeetingInput = {
      assigned_to_id: assignedTo, scheduled_at: zonedInputToIso(scheduledAt, timeZone), duration_minutes: Number(duration),
      location: location.trim() || null, notes: notes.trim() || null,
    }
    try {
      await save.mutateAsync(meeting ? { id: meeting.id, ...input } : { lead_id: lead.id, ...input })
      toast.success(meeting ? 'Reunião atualizada' : 'Reunião agendada')
      onClose()
    } catch (err) {
      setError(err instanceof ApiError ? err.message : 'Erro inesperado. Tente novamente.')
    }
  }

  return (
    <Dialog open onClose={onClose} title={meeting ? 'Reagendar reunião' : 'Agendar reunião'} description={lead.name}
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button type="submit" form="meeting-form" loading={save.isPending}>Salvar</Button></>}>
      <form id="meeting-form" onSubmit={submit} noValidate className="space-y-3">
        {error && <Alert tone="error">{error}</Alert>}
        <SelectField label="Executivo" placeholder="Escolha quem conduz" value={assignedTo} onChange={(event) => setAssignedTo(event.target.value)}
          options={(members.data ?? []).map((member) => ({ value: member.id, label: member.name }))} />
        <div className="grid gap-3 sm:grid-cols-2">
          <InputField label="Data e hora" type="datetime-local" value={scheduledAt} onChange={(event) => setScheduledAt(event.target.value)}
            hint="No fuso da organização." />
          <SelectField label="Duração" value={duration} onChange={(event) => setDuration(event.target.value)}
            options={[15, 30, 45, 60, 90].map((minutes) => ({ value: String(minutes), label: `${minutes} min` }))} />
        </div>
        <InputField label="Local ou link" value={location} onChange={(event) => setLocation(event.target.value)} placeholder="Ex.: https://meet…" />
        <TextareaField label="Observações" rows={2} value={notes} onChange={(event) => setNotes(event.target.value)} />
      </form>
    </Dialog>
  )
}
