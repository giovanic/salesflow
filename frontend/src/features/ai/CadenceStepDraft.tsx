import { Button } from '@/components/ui'
import { toast } from '@/stores/toast'
import { AiPanel } from './AiPanel'
import { useAiApplied } from './api'
import { aiErrorFromException } from './errors'

type Draft = { assunto: string; corpo: string }

/** Rascunho de e-mail de um passo de cadência. "Usar" preenche assunto e corpo do passo; salvar continua com a pessoa. */
export function CadenceStepDraft({ cadenceId, position, onUse }: {
  cadenceId: string
  position: number
  onUse: (draft: Draft) => void
}) {
  const applied = useAiApplied()

  const use = async (draft: Draft, id: string) => {
    onUse(draft)
    try {
      await applied.mutateAsync({ id, applied_action: 'step' })
    } catch (err) {
      toast.error(aiErrorFromException(err))
    }
  }

  return (
    <div className="-mx-5 border-y border-slate-100 bg-slate-50/60">
      <AiPanel<Draft> feature="cadence_step_draft" subject={{ cadence_id: cadenceId }} params={{ posicao: position }} generateLabel="Escrever o e-mail">
        {(draft, request) => (
          <div className="space-y-2 text-sm">
            <p className="font-medium text-slate-900">{draft.assunto}</p>
            <p className="rounded-lg bg-white p-3 whitespace-pre-line text-slate-700 ring-1 ring-slate-200">{draft.corpo}</p>
            <Button size="sm" variant="secondary" onClick={() => void use(draft, request.id)}>Usar</Button>
          </div>
        )}
      </AiPanel>
    </div>
  )
}
