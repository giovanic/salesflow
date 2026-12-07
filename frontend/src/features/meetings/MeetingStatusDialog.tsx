import { useState } from 'react'
import { Alert, Button, Dialog, InputField } from '@/components/ui'
import { ApiError } from '@/lib/api'
import type { Meeting } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useChangeMeetingStatus, type StatusInput } from './api'
import { MeetingFormDialog } from './MeetingFormDialog'

type Outcome = StatusInput['status']

const copy: Record<Outcome, { title: string; confirm: string; done: string }> = {
  held: { title: 'Reunião realizada', confirm: 'Marcar como realizada', done: 'Reunião marcada como realizada' },
  no_show: { title: 'Lead não compareceu', confirm: 'Marcar não comparecimento', done: 'Não comparecimento registrado' },
  canceled: { title: 'Cancelar reunião', confirm: 'Cancelar reunião', done: 'Reunião cancelada' },
}

/** Ações rápidas de uma reunião agendada. Realizada e Não compareceu só valem depois do horário marcado. */
export function MeetingActions({ meeting }: { meeting: Meeting }) {
  const [dialog, setDialog] = useState<Outcome | 'reschedule' | null>(null)
  const [now] = useState(Date.now)
  if (meeting.status !== 'scheduled' || meeting.can_edit === false) return null
  const started = new Date(meeting.scheduled_at).getTime() <= now
  const notYet = started ? undefined : 'Disponível depois do horário da reunião'

  return (
    <div className="flex flex-wrap justify-end gap-1">
      <Button size="sm" variant="ghost" disabled={!started} title={notYet} onClick={() => setDialog('held')}>Realizada</Button>
      <Button size="sm" variant="ghost" disabled={!started} title={notYet} onClick={() => setDialog('no_show')}>Não compareceu</Button>
      <Button size="sm" variant="ghost" onClick={() => setDialog('reschedule')}>Reagendar</Button>
      <Button size="sm" variant="ghost" className="text-red-700" onClick={() => setDialog('canceled')}>Cancelar</Button>
      {dialog === 'reschedule' && <MeetingFormDialog meeting={meeting} lead={meeting.lead} onClose={() => setDialog(null)} />}
      {dialog && dialog !== 'reschedule' && <MeetingStatusDialog meeting={meeting} status={dialog} onClose={() => setDialog(null)} />}
    </div>
  )
}

/** Registra o resultado: realizada (com resultado opcional), não compareceu ou cancelada (motivo obrigatório). */
export function MeetingStatusDialog({ meeting, status, onClose }: { meeting: Meeting; status: Outcome; onClose: () => void }) {
  const change = useChangeMeetingStatus()
  const [text, setText] = useState('')
  const [error, setError] = useState<string | null>(null)
  const texts = copy[status]

  const submit = async () => {
    setError(null)
    const value = text.trim()
    if (status === 'canceled' && !value) return setError('Informe o motivo do cancelamento.')
    try {
      await change.mutateAsync({
        id: meeting.id, status,
        ...(value ? (status === 'canceled' ? { canceled_reason: value } : { outcome: value }) : {}),
      })
      toast.success(texts.done)
      onClose()
    } catch (err) {
      setError(err instanceof ApiError ? err.message : 'Erro inesperado. Tente novamente.')
    }
  }

  return (
    <Dialog open onClose={onClose} title={texts.title} description={meeting.lead.name}
      footer={<><Button variant="secondary" onClick={onClose}>Voltar</Button><Button variant={status === 'canceled' ? 'danger' : 'primary'} loading={change.isPending} onClick={submit}>{texts.confirm}</Button></>}>
      <div className="space-y-3">
        {error && <Alert tone="error">{error}</Alert>}
        <InputField label={status === 'canceled' ? 'Motivo' : 'Resultado'} value={text} onChange={(event) => setText(event.target.value)} maxLength={160} autoFocus
          placeholder={status === 'canceled' ? 'Ex.: Lead pediu para remarcar' : status === 'held' ? 'Ex.: Pediu proposta' : 'Opcional'} />
      </div>
    </Dialog>
  )
}
