import { useState } from 'react'
import { Button, SelectField } from '@/components/ui'
import { toast } from '@/stores/toast'
import { AiPanel } from './AiPanel'
import { useAiApplied } from './api'
import { aiErrorFromException } from './errors'

type Draft = { assunto: string | null; corpo: string }

const tones = [{ value: 'neutro', label: 'Neutro' }, { value: 'formal', label: 'Formal' }, { value: 'informal', label: 'Informal' }]

/** Sugestão de resposta da IA acima do campo da mensagem. "Usar" só preenche o campo: enviar continua com a pessoa. */
export function ReplyDraft({ conversationId, onUse }: { conversationId: string; onUse: (body: string) => void }) {
  const applied = useAiApplied()
  const [tone, setTone] = useState('neutro')

  const use = async (draft: Draft, id: string) => {
    onUse(draft.corpo)
    try {
      await applied.mutateAsync({ id, applied_action: 'reply' })
    } catch (err) {
      toast.error(aiErrorFromException(err))
    }
  }

  return (
    <div className="-mx-5 rounded-lg border-y border-slate-100 bg-slate-50/60">
      <div className="px-5 pt-3">
        <div className="w-40"><SelectField label="Tom" value={tone} onChange={(event) => setTone(event.target.value)} options={tones} /></div>
      </div>
      <AiPanel<Draft> feature="reply_draft" subject={{ conversation_id: conversationId }} params={{ tom: tone }} generateLabel="Sugerir resposta">
        {(draft, request) => (
          <div className="space-y-2 text-sm">
            <p className="rounded-lg bg-white p-3 whitespace-pre-line text-slate-700 ring-1 ring-slate-200">{draft.corpo}</p>
            <Button size="sm" variant="secondary" onClick={() => void use(draft, request.id)}>Usar</Button>
          </div>
        )}
      </AiPanel>
    </div>
  )
}
