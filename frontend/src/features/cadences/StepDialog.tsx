import { useState } from 'react'
import { Alert, Button, Dialog, InputField, SelectField, TextareaField } from '@/components/ui'
import { useAiAvailable } from '@/features/ai/available'
import { CadenceStepDraft } from '@/features/ai/CadenceStepDraft'
import { useSession } from '@/features/auth/session'
import type { CadenceStep, StepKind } from '@/lib/types'
import { useWhatsappTemplates } from './api'
import { stepKinds, VARIABLES } from './labels'

const emptyStep: CadenceStep = {
  kind: 'email', wait_minutes: 0, subject: '', body: '', template_name: null, template_language: null, template_params: [],
  reply_in_thread: false,
}

const variablesHint = `Variáveis: ${VARIABLES.map((name) => `{{${name}}}`).join(' ')} — com padrão: {{contato.primeiro_nome|tudo bem}}`

/** Cria ou edita um passo. A espera conta a partir do passo anterior (o primeiro, da inscrição). */
export function StepDialog({ step, number, cadenceId, onSave, onClose }: {
  step: CadenceStep | null
  number: number
  /** Cadência já salva: habilita o rascunho com IA. */
  cadenceId?: string
  onSave: (step: CadenceStep) => void
  onClose: () => void
}) {
  const [draft, setDraft] = useState<CadenceStep>(step ?? emptyStep)
  const [days, setDays] = useState(String(Math.floor(draft.wait_minutes / 1440)))
  const [hours, setHours] = useState(String(Math.floor((draft.wait_minutes % 1440) / 60)))
  const [error, setError] = useState<string | null>(null)
  const templates = useWhatsappTemplates(draft.kind === 'whatsapp')
  const template = templates.data?.find((item) => item.name === draft.template_name)
  const paramsCount = template?.params_count ?? draft.template_params.length
  const set = (changes: Partial<CadenceStep>) => setDraft({ ...draft, ...changes })
  const { can } = useSession()
  const aiAvailable = useAiAvailable() && can('campaigns.manage') && Boolean(cadenceId)
  const [writing, setWriting] = useState(false)

  const submit = () => {
    setError(null)
    const waitMinutes = (Number(days) || 0) * 1440 + (Number(hours) || 0) * 60
    if (draft.kind === 'email' && !draft.body?.trim()) return setError('Escreva o corpo do e-mail.')
    if ((draft.kind === 'email' && !draft.reply_in_thread || draft.kind === 'task') && !draft.subject?.trim()) {
      return setError('Informe o assunto.')
    }
    if (draft.kind === 'whatsapp' && !draft.template_name) return setError('Escolha o modelo aprovado.')
    onSave({
      ...draft, wait_minutes: waitMinutes,
      subject: draft.kind === 'email' && draft.reply_in_thread ? null : draft.subject?.trim() || null,
      body: draft.body?.trim() || null,
      template_params: draft.kind === 'whatsapp' ? Array.from({ length: paramsCount }, (_, index) => draft.template_params[index] ?? '') : [],
      reply_in_thread: draft.kind === 'email' && draft.reply_in_thread,
    })
  }

  return (
    <Dialog open onClose={onClose} title={step ? `Editar o passo ${number}` : `Novo passo ${number}`}
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button onClick={submit}>Aplicar</Button></>}>
      <div className="space-y-3">
        {error && <Alert tone="error">{error}</Alert>}
        <SelectField label="Tipo" value={draft.kind} onChange={(event) => set({ kind: event.target.value as StepKind })}
          options={Object.entries(stepKinds).map(([value, kind]) => ({ value, label: kind.label }))} />
        <div className="grid grid-cols-2 gap-3">
          <InputField label="Esperar (dias)" type="number" min={0} max={60} value={days} onChange={(event) => setDays(event.target.value)} />
          <InputField label="e horas" type="number" min={0} max={23} value={hours} onChange={(event) => setHours(event.target.value)} />
        </div>

        {draft.kind === 'email' && (
          <>
            <label className="flex items-start gap-2 text-sm">
              <input type="checkbox" className="mt-0.5" checked={draft.reply_in_thread} onChange={(event) => set({ reply_in_thread: event.target.checked })} />
              <span><span className="font-medium text-slate-800">Responder na mesma conversa</span><br />
                <span className="text-slate-500">Sai como resposta ao e-mail anterior da cadência ("Re: …").</span></span>
            </label>
            {aiAvailable && cadenceId && (writing ? (
              <CadenceStepDraft cadenceId={cadenceId} position={number}
                onUse={(ai) => { set({ subject: draft.reply_in_thread ? draft.subject : ai.assunto, body: ai.corpo }); setWriting(false) }} />
            ) : (
              <Button size="sm" variant="secondary" onClick={() => setWriting(true)}>Escrever com IA</Button>
            ))}
            {!draft.reply_in_thread && (
              <InputField label="Assunto" maxLength={250} value={draft.subject ?? ''} onChange={(event) => set({ subject: event.target.value })} />
            )}
            <TextareaField label="Mensagem" rows={7} value={draft.body ?? ''} hint={variablesHint} onChange={(event) => set({ body: event.target.value })} />
            <p className="text-xs text-slate-500">A assinatura (nome, dados da conta de e-mail e logo da empresa) e o rodapé de descadastro são acrescentados automaticamente.</p>
          </>
        )}

        {draft.kind === 'whatsapp' && (
          <>
            {templates.data && templates.data.length === 0 && (
              <Alert tone="info">Nenhum modelo aprovado. Sincronize os modelos da conta de WhatsApp em Integrações.</Alert>
            )}
            <SelectField label="Modelo aprovado" placeholder="Escolha…" value={draft.template_name ?? ''}
              onChange={(event) => {
                const chosen = templates.data?.find((item) => item.name === event.target.value)
                set({ template_name: event.target.value || null, template_language: chosen?.language ?? 'pt_BR', template_params: [] })
              }}
              options={(templates.data ?? []).map((item) => ({ value: item.name, label: item.name }))} />
            {template?.body && <p className="rounded-lg bg-slate-50 px-3 py-2 text-sm text-slate-600">{template.body}</p>}
            {Array.from({ length: paramsCount }, (_, index) => (
              <InputField key={index} label={`Parâmetro {{${index + 1}}}`} value={draft.template_params[index] ?? ''}
                hint={index === 0 ? variablesHint : undefined}
                onChange={(event) => {
                  const params = [...draft.template_params]
                  params[index] = event.target.value
                  set({ template_params: params })
                }} />
            ))}
          </>
        )}

        {draft.kind === 'call' && (
          <TextareaField label="Roteiro da ligação" rows={5} value={draft.body ?? ''} hint="Vira uma tarefa para o dono do lead, com o telefone do contato."
            onChange={(event) => set({ body: event.target.value })} />
        )}

        {draft.kind === 'task' && (
          <>
            <InputField label="Assunto" maxLength={160} value={draft.subject ?? ''} onChange={(event) => set({ subject: event.target.value })} />
            <TextareaField label="Instruções" rows={4} value={draft.body ?? ''} onChange={(event) => set({ body: event.target.value })} />
          </>
        )}
        {(draft.kind === 'call' || draft.kind === 'task') && (
          <p className="text-xs text-slate-500">A cadência espera a tarefa ser concluída para seguir.</p>
        )}
      </div>
    </Dialog>
  )
}
