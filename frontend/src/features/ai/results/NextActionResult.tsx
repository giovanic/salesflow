import { useState } from 'react'
import { Button, Dialog } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { LogCallDialog } from '@/features/campaigns/LogCallDialog'
import { usePipelineStages } from '@/features/crm/api'
import { LostReasonDialog } from '@/features/crm/components/LostReasonDialog'
import { ActivityForm } from '@/features/crm/components/RecordTimeline'
import { useMoveLead } from '@/features/crm/useMoveLead'
import { MeetingFormDialog } from '@/features/meetings/MeetingFormDialog'
import type { Lead } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useAiApplied } from '../api'
import { aiErrorFromException } from '../errors'
import type { AiRequest, NextAction } from '../types'

const whenLabels = { hoje: 'Hoje', amanha: 'Amanhã', esta_semana: 'Esta semana' } as const

const pad = (value: number) => String(value).padStart(2, '0')

/** Prazo da tarefa sugerida, no formato do campo datetime-local (hora local). */
function dueFor(when: NextAction['quando'], now = new Date()): string {
  const date = new Date(now)
  if (when === 'amanha') date.setDate(date.getDate() + 1)
  if (when === 'esta_semana') date.setDate(date.getDate() + Math.max(0, 5 - date.getDay()))
  date.setHours(when === 'hoje' ? 18 : 9, 0, 0, 0)
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}T${pad(date.getHours())}:${pad(date.getMinutes())}`
}

type Open = 'call' | 'task' | 'meeting' | null

/**
 * Próxima ação sugerida. Cada botão registra que a sugestão foi usada e abre o fluxo de sempre (diálogo de ligação,
 * formulário de tarefa, agendamento, mudança de etapa): nada é gravado no CRM sem a pessoa confirmar.
 */
export function NextActionResult({ result, request, lead }: { result: NextAction; request: AiRequest<NextAction>; lead: Lead }) {
  const { can } = useSession()
  const applied = useAiApplied()
  const stages = usePipelineStages()
  const mover = useMoveLead()
  const [open, setOpen] = useState<Open>(null)
  const manage = can('leads.manage') && lead.can_edit !== false
  const target = result.acao === 'move_stage' ? stages.data?.find((stage) => stage.name === result.etapa_sugerida)
    : result.acao === 'discard' ? stages.data?.find((stage) => stage.kind === 'lost') : undefined

  const use = async (then: () => void | Promise<void>) => {
    try {
      await applied.mutateAsync({ id: request.id, applied_action: result.acao })
    } catch (err) {
      return toast.error(aiErrorFromException(err))
    }
    await then()
  }

  const copy = async () => {
    await navigator.clipboard?.writeText(result.rascunho ?? '')
    toast.success('Rascunho copiado')
  }

  const action = (() => {
    switch (result.acao) {
      case 'call': return manage && { label: 'Registrar ligação', run: () => setOpen('call') }
      case 'task': return manage && { label: 'Criar tarefa', run: () => setOpen('task') }
      case 'meeting': return can('meetings.manage') && { label: 'Agendar reunião', run: () => setOpen('meeting') }
      case 'move_stage': return manage && target && { label: `Mover para ${target.name}`, run: () => mover.move(lead, target) }
      case 'discard': return manage && target && { label: 'Descartar lead', run: () => mover.move(lead, target) }
      case 'email':
      case 'whatsapp': return result.rascunho ? { label: 'Copiar rascunho', run: copy } : null
      default: return null
    }
  })()

  return (
    <div className="space-y-2 text-sm">
      <p className="font-medium text-slate-900">{result.titulo}</p>
      <p className="text-slate-600">{result.motivo}</p>
      <p className="text-xs text-slate-500">Quando: {whenLabels[result.quando]}</p>
      {result.rascunho && <p className="rounded-lg bg-slate-50 p-3 whitespace-pre-line text-slate-700">{result.rascunho}</p>}
      {action && <Button size="sm" loading={applied.isPending} onClick={() => void use(action.run)}>{action.label}</Button>}

      {open === 'call' && (
        <LogCallDialog lead={{ id: lead.id, name: lead.contact?.name ?? lead.name, phone: lead.contact?.phone }} onClose={() => setOpen(null)} />
      )}
      {open === 'task' && (
        <Dialog open onClose={() => setOpen(null)} title="Criar tarefa" description={lead.name}>
          <ActivityForm target={{ lead_id: lead.id }} onDone={() => setOpen(null)}
            initial={{ kind: 'task', subject: result.titulo, body: result.motivo, due_at: dueFor(result.quando) }} />
        </Dialog>
      )}
      {open === 'meeting' && <MeetingFormDialog lead={{ id: lead.id, name: lead.name }} onClose={() => setOpen(null)} />}
      {mover.pending && (
        <LostReasonDialog stageName={mover.pending.stage.name} loading={mover.saving} error={mover.error}
          onClose={mover.cancel} onConfirm={(reason) => void mover.confirmLost(reason)} />
      )}
    </div>
  )
}
