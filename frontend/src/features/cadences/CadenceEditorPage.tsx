import { useState } from 'react'
import { Link, useNavigate, useParams } from 'react-router'
import { ArrowDown, ArrowUp, Plus } from 'lucide-react'
import { Alert, Badge, Button, Card, CardHeader, Dialog, InputField, PageHeader, PageLoader, SelectField, TextareaField } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { RecordPicker, type PickedRecord } from '@/features/crm/components/RecordPicker'
import { ApiError } from '@/lib/api'
import type { Cadence, CadenceStep } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useCadence, useDuplicateCadence, usePreviewCadence, useSaveCadence, type CadenceInput } from './api'
import { cadenceStatuses, stepDays, stepKinds, waitLabel } from './labels'
import { SendWindowFields } from './SendWindowFields'
import { StepDialog } from './StepDialog'

const NEW_ID = 'nova'

const blank: Cadence = {
  id: '', name: '', description: null, status: 'draft', send_days: [1, 2, 3, 4, 5], send_start_minute: 540,
  send_end_minute: 1080, stop_on_meeting: true, locked: false, campaigns_count: 0, steps: [], created_at: '', updated_at: '',
}

/** Erros "Passo N: …" do backend vão para o cartão do passo; o resto, para o topo. */
function splitErrors(error: unknown): { general: string | null; steps: Record<number, string> } {
  if (!(error instanceof ApiError)) return { general: 'Erro inesperado. Tente novamente.', steps: {} }
  const base = (error.details as { base?: unknown } | undefined)?.base
  const messages = Array.isArray(base) && base.length > 0 ? (base as string[]) : [error.message]
  const steps: Record<number, string> = {}
  const rest: string[] = []
  for (const message of messages) {
    const match = /^Passo (\d+): (.*)$/.exec(message)
    if (match) steps[Number(match[1])] = match[2]
    else rest.push(message)
  }
  return { general: rest.join(' ') || (Object.keys(steps).length > 0 ? 'Corrija os passos destacados.' : null), steps }
}

export function CadenceEditorPage() {
  const { id = NEW_ID } = useParams()
  const isNew = id === NEW_ID
  const cadence = useCadence(id, !isNew)

  if (isNew) return <Editor key={NEW_ID} cadence={blank} />
  if (cadence.isPending) return <PageLoader />
  if (cadence.isError) return <Alert tone="error">Cadência não encontrada.</Alert>
  return <Editor key={cadence.data.id + cadence.data.updated_at} cadence={cadence.data} />
}

function Editor({ cadence }: { cadence: Cadence }) {
  const navigate = useNavigate()
  const { can } = useSession()
  const manage = can('campaigns.manage')
  const save = useSaveCadence()
  const duplicate = useDuplicateCadence()
  const [draft, setDraft] = useState<CadenceInput & { steps: CadenceStep[] }>({
    name: cadence.name, description: cadence.description, status: cadence.status, send_days: cadence.send_days,
    send_start_minute: cadence.send_start_minute, send_end_minute: cadence.send_end_minute,
    stop_on_meeting: cadence.stop_on_meeting, steps: cadence.steps,
  })
  const [editing, setEditing] = useState<{ index: number; step: CadenceStep | null } | null>(null)
  const [errors, setErrors] = useState<{ general: string | null; steps: Record<number, string> }>({ general: null, steps: {} })
  const [previewing, setPreviewing] = useState(false)
  const editableSteps = manage && !cadence.locked
  const days = stepDays(draft.steps)

  const setSteps = (steps: CadenceStep[]) => setDraft({ ...draft, steps })
  const move = (index: number, offset: number) => {
    const steps = [...draft.steps]
    ;[steps[index], steps[index + offset]] = [steps[index + offset], steps[index]]
    setSteps(steps)
  }
  const applyStep = (step: CadenceStep) => {
    if (!editing) return
    const steps = [...draft.steps]
    if (editing.step) steps[editing.index] = { ...editing.step, ...step }
    else steps.splice(editing.index, 0, step)
    setSteps(steps)
    setEditing(null)
  }

  const submit = async () => {
    setErrors({ general: null, steps: {} })
    if (!draft.name.trim()) return setErrors({ general: 'Informe o nome da cadência.', steps: {} })
    const { steps, ...settings } = draft
    try {
      const saved = await save.mutateAsync({
        id: cadence.id || undefined, ...settings, name: draft.name.trim(),
        ...(cadence.locked ? {} : { steps: steps.map(({ position: _position, ...step }) => step) }),
      })
      toast.success(cadence.id ? 'Cadência salva' : 'Cadência criada')
      if (!cadence.id) navigate(`/cadencias/${saved.id}`, { replace: true })
    } catch (err) {
      setErrors(splitErrors(err))
    }
  }

  const copy = async () => {
    try {
      const created = await duplicate.mutateAsync(cadence.id)
      toast.success('Cópia criada como rascunho')
      navigate(`/cadencias/${created.id}`)
    } catch (err) {
      toast.error(err instanceof ApiError ? err.message : 'Erro inesperado. Tente novamente.')
    }
  }

  return (
    <div className="space-y-6">
      <PageHeader
        title={cadence.id ? cadence.name : 'Nova cadência'}
        description={<Link to="/cadencias" className="hover:underline">← Cadências</Link>}
        actions={<>
          {cadence.id && <Button variant="secondary" onClick={() => setPreviewing(true)}>Pré-visualizar</Button>}
          {cadence.id && manage && <Button variant="secondary" loading={duplicate.isPending} onClick={copy}>Duplicar</Button>}
          {manage && <Button loading={save.isPending} onClick={submit}>Salvar</Button>}
        </>}
      />
      {errors.general && <Alert tone="error">{errors.general}</Alert>}
      {cadence.locked && (
        <Alert tone="info">
          Esta cadência está em uso por campanha iniciada ({cadence.campaigns_count}): os passos não mudam. Nome, descrição e janela
          de envio podem mudar; para outra sequência, use Duplicar.
        </Alert>
      )}

      <div className="grid gap-6 lg:grid-cols-[22rem_1fr]">
        <Card className="space-y-4 p-5">
          <fieldset className="space-y-4" disabled={!manage}>
            <InputField label="Nome" maxLength={120} value={draft.name} onChange={(event) => setDraft({ ...draft, name: event.target.value })} />
            <TextareaField label="Descrição" rows={2} maxLength={2000} value={draft.description ?? ''}
              onChange={(event) => setDraft({ ...draft, description: event.target.value || null })} />
            <SelectField label="Situação" value={draft.status} onChange={(event) => setDraft({ ...draft, status: event.target.value as Cadence['status'] })}
              options={Object.entries(cadenceStatuses).map(([value, status]) => ({ value, label: status.label }))} />
            <SendWindowFields value={draft} onChange={(window) => setDraft({ ...draft, ...window })} />
            <label className="flex items-start gap-2 text-sm">
              <input type="checkbox" className="mt-0.5" checked={draft.stop_on_meeting}
                onChange={(event) => setDraft({ ...draft, stop_on_meeting: event.target.checked })} />
              <span><span className="font-medium text-slate-800">Parar quando houver reunião</span><br />
                <span className="text-slate-500">Reunião agendada com o lead interrompe a cadência.</span></span>
            </label>
          </fieldset>
        </Card>

        <Card>
          <CardHeader title="Passos" description="Resposta, reunião, lead ganho/perdido e descadastro interrompem a sequência."
            actions={editableSteps && (
              <Button size="sm" variant="ghost" onClick={() => setEditing({ index: draft.steps.length, step: null })}>
                <Plus className="size-4" aria-hidden="true" />Adicionar passo
              </Button>
            )} />
          {draft.steps.length === 0 ? (
            <p className="px-5 py-6 text-sm text-slate-500">Nenhum passo ainda. Comece por um e-mail ou uma ligação.</p>
          ) : (
            <ol className="space-y-3 p-5">
              {draft.steps.map((step, index) => {
                const number = index + 1
                const kind = stepKinds[step.kind]
                const Icon = kind.icon
                const error = errors.steps[number]
                return (
                  <li key={step.id ?? `novo-${index}`} aria-label={`Passo ${number}`}
                    className={`rounded-lg p-4 ring-1 ${error ? 'ring-red-300' : 'ring-slate-200'}`}>
                    <div className="flex flex-wrap items-start justify-between gap-3">
                      <div className="flex min-w-0 gap-3">
                        <span className="flex size-9 shrink-0 items-center justify-center rounded-full bg-brand-50 text-brand-700">
                          <Icon className="size-4" aria-hidden="true" />
                        </span>
                        <div className="min-w-0">
                          <div className="flex flex-wrap items-center gap-2">
                            <Badge tone="brand">Dia {days[index]}</Badge>
                            <span className="text-sm font-medium text-slate-900">{kind.label}</span>
                            <span className="text-xs text-slate-500">{index === 0 ? (step.wait_minutes ? waitLabel(step.wait_minutes).replace('depois', 'após a inscrição') : 'na inscrição') : waitLabel(step.wait_minutes)}</span>
                          </div>
                          <p className="mt-1 truncate text-sm text-slate-800">
                            {step.kind === 'whatsapp' ? `Modelo: ${step.template_name ?? '—'}`
                              : step.kind === 'email' && step.reply_in_thread ? 'Resposta na mesma conversa' : step.subject}
                          </p>
                          {step.body && <p className="mt-0.5 line-clamp-2 text-sm whitespace-pre-line text-slate-500">{step.body}</p>}
                          {error && <p className="mt-1 text-sm text-red-600">{error}</p>}
                        </div>
                      </div>
                      {editableSteps && (
                        <div className="flex gap-1">
                          {index > 0 && (
                            <Button size="sm" variant="ghost" aria-label={`Mover o passo ${number} para cima`} onClick={() => move(index, -1)}>
                              <ArrowUp className="size-4" aria-hidden="true" />
                            </Button>
                          )}
                          {index < draft.steps.length - 1 && (
                            <Button size="sm" variant="ghost" aria-label={`Mover o passo ${number} para baixo`} onClick={() => move(index, 1)}>
                              <ArrowDown className="size-4" aria-hidden="true" />
                            </Button>
                          )}
                          <Button size="sm" variant="ghost" aria-label={`Adicionar passo depois do ${number}`} onClick={() => setEditing({ index: index + 1, step: null })}>
                            <Plus className="size-4" aria-hidden="true" />
                          </Button>
                          <Button size="sm" variant="ghost" aria-label={`Editar o passo ${number}`} onClick={() => setEditing({ index, step })}>Editar</Button>
                          <Button size="sm" variant="ghost" className="text-red-700" aria-label={`Remover o passo ${number}`}
                            onClick={() => setSteps(draft.steps.filter((_, position) => position !== index))}>Remover</Button>
                        </div>
                      )}
                    </div>
                  </li>
                )
              })}
            </ol>
          )}
        </Card>
      </div>

      {editing && <StepDialog step={editing.step} number={editing.index + 1} cadenceId={cadence.id || undefined} onSave={applyStep} onClose={() => setEditing(null)} />}
      {previewing && <PreviewDialog cadenceId={cadence.id} onClose={() => setPreviewing(false)} />}
    </div>
  )
}

/** Como os passos (já salvos) ficam para um lead, com as variáveis preenchidas. */
function PreviewDialog({ cadenceId, onClose }: { cadenceId: string; onClose: () => void }) {
  const preview = usePreviewCadence()
  const [lead, setLead] = useState<PickedRecord | null>(null)

  const choose = (picked: PickedRecord | null) => {
    setLead(picked)
    if (picked) preview.mutate({ id: cadenceId, leadId: picked.id })
  }

  return (
    <Dialog open onClose={onClose} title="Pré-visualizar com um lead" footer={<Button variant="secondary" onClick={onClose}>Fechar</Button>}>
      <div className="space-y-3">
        <RecordPicker kind="leads" label="Lead" value={lead} onChange={choose} />
        {preview.isError && <Alert tone="error">Não foi possível pré-visualizar.</Alert>}
        {preview.data && (
          <ol className="max-h-96 space-y-3 overflow-y-auto">
            {preview.data.map((step) => (
              <li key={step.position} className="rounded-lg p-3 text-sm ring-1 ring-slate-200">
                <p className="font-medium text-slate-900">Dia {step.day} · {stepKinds[step.kind].label}</p>
                {step.subject && <p className="mt-1 text-slate-800">{step.subject}</p>}
                {step.template_name && <p className="mt-1 text-slate-800">Modelo {step.template_name}: {step.template_params.join(' · ')}</p>}
                {step.body && <p className="mt-1 whitespace-pre-line text-slate-600">{step.body}</p>}
              </li>
            ))}
          </ol>
        )}
      </div>
    </Dialog>
  )
}
