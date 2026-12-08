import { useState } from 'react'
import { Alert, Button, Dialog, TextareaField } from '@/components/ui'
import { ApiError } from '@/lib/api'
import { toast } from '@/stores/toast'
import { useLogCall, type CallOutcome } from './api'
import { callOutcomes } from './labels'

/**
 * Registra uma ligação (atividade `call`). Vinda de uma tarefa de cadência, conclui a tarefa e a cadência segue.
 * "Pediu para não ligar" bloqueia o telefone e interrompe a cadência do lead.
 */
export function LogCallDialog({ lead, taskId, onClose }: {
  lead: { id: string; name: string; phone?: string | null }
  taskId?: string
  onClose: () => void
}) {
  const log = useLogCall()
  const [outcome, setOutcome] = useState<CallOutcome | null>(null)
  const [notes, setNotes] = useState('')
  const [error, setError] = useState<string | null>(null)

  const submit = async () => {
    setError(null)
    if (!outcome) return setError('Escolha o resultado da ligação.')
    try {
      await log.mutateAsync({ leadId: lead.id, outcome, notes: notes.trim() || null, ...(taskId ? { task_id: taskId } : {}) })
      toast.success('Ligação registrada')
      onClose()
    } catch (err) {
      setError(err instanceof ApiError ? err.message : 'Erro inesperado. Tente novamente.')
    }
  }

  return (
    <Dialog open onClose={onClose} title={`Registrar ligação · ${lead.name}`}
      description={lead.phone ? <a href={`tel:${lead.phone}`} className="text-brand-700 hover:underline">{lead.phone}</a> : undefined}
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button loading={log.isPending} onClick={submit}>Registrar</Button></>}>
      <div className="space-y-3">
        {error && <Alert tone="error">{error}</Alert>}
        <fieldset className="space-y-2 text-sm">
          <legend className="mb-1.5 font-medium text-slate-700">Resultado</legend>
          {Object.entries(callOutcomes).map(([value, label]) => (
            <label key={value} className="flex items-center gap-2">
              <input type="radio" name="call-outcome" checked={outcome === value} onChange={() => setOutcome(value as CallOutcome)} />
              {label}
            </label>
          ))}
        </fieldset>
        {outcome === 'do_not_call' && (
          <Alert tone="info">
            {lead.phone ? `O telefone ${lead.phone} será bloqueado` : 'O telefone do contato será bloqueado'} para ligações (lista de
            descadastros) e a cadência deste lead será interrompida.
          </Alert>
        )}
        <TextareaField label="Anotações" rows={3} maxLength={10000} value={notes} onChange={(event) => setNotes(event.target.value)} />
        {taskId && <p className="text-xs text-slate-500">A tarefa da ligação será concluída e a cadência segue para o próximo passo.</p>}
      </div>
    </Dialog>
  )
}
