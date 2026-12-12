import { useState } from 'react'
import { ArrowDown, ArrowUp, Plus, Tags } from 'lucide-react'
import { Alert, Badge, Button, Card, CardHeader, ColorBadge, Dialog, EmptyState, InputField, PageLoader, SelectField } from '@/components/ui'
import { useDeleteStage, useDeleteTag, usePipelineStages, useReorderStages, useSaveStage, useSaveTag, useTags } from '@/features/crm/api'
import { stageKindLabels } from '@/features/crm/labels'
import { ApiError } from '@/lib/api'
import { colorClasses, colorOptions } from '@/lib/colors'
import { cn } from '@/lib/cn'
import type { ColorToken, PipelineStage, StageKind, Tag } from '@/lib/types'
import { toast } from '@/stores/toast'

const errorMessage = (error: unknown) => (error instanceof ApiError ? error.message : 'Erro inesperado.')

export function PipelineSettingsPage() {
  return (
    <div className="space-y-6">
      <StagesCard />
      <TagsCard />
    </div>
  )
}

function StagesCard() {
  const stages = usePipelineStages()
  const reorder = useReorderStages()
  const [editing, setEditing] = useState<PipelineStage | 'new' | null>(null)
  const [deleting, setDeleting] = useState<PipelineStage | null>(null)

  const move = async (index: number, offset: number) => {
    const ids = (stages.data ?? []).map((stage) => stage.id)
    const [id] = ids.splice(index, 1)
    ids.splice(index + offset, 0, id)
    try {
      await reorder.mutateAsync(ids)
    } catch (error) {
      toast.error(errorMessage(error))
    }
  }

  return (
    <Card>
      <CardHeader
        title="Etapas do pipeline"
        description="Leads novos entram na primeira etapa em andamento. Etapas de descarte pedem o motivo."
        actions={<Button size="sm" onClick={() => setEditing('new')}><Plus className="size-4" aria-hidden="true" />Nova etapa</Button>}
      />
      {stages.isPending ? (
        <PageLoader />
      ) : (
        <ol className="divide-y divide-slate-100">
          {stages.data?.map((stage, index) => (
            <li key={stage.id} className="flex flex-wrap items-center gap-3 px-5 py-3">
              <div className="flex flex-col">
                <button type="button" aria-label={`Subir ${stage.name}`} disabled={index === 0 || reorder.isPending} onClick={() => move(index, -1)} className="text-slate-400 hover:text-slate-700 disabled:opacity-30"><ArrowUp className="size-4" /></button>
                <button type="button" aria-label={`Descer ${stage.name}`} disabled={index === (stages.data?.length ?? 0) - 1 || reorder.isPending} onClick={() => move(index, 1)} className="text-slate-400 hover:text-slate-700 disabled:opacity-30"><ArrowDown className="size-4" /></button>
              </div>
              <span className={cn('size-2.5 rounded-full', colorClasses[stage.color].dot)} aria-hidden="true" />
              <span className="flex-1 font-medium text-slate-900">{stage.name}</span>
              <Badge tone={stage.kind === 'won' ? 'success' : stage.kind === 'lost' ? 'danger' : 'neutral'}>{stageKindLabels[stage.kind]}</Badge>
              <span className="w-20 text-right text-sm text-slate-500">{stage.leads_count ?? 0} {stage.leads_count === 1 ? 'lead' : 'leads'}</span>
              <Button size="sm" variant="ghost" onClick={() => setEditing(stage)}>Editar</Button>
              <Button size="sm" variant="ghost" className="text-red-700" onClick={() => setDeleting(stage)}>Excluir</Button>
            </li>
          ))}
        </ol>
      )}
      {editing && <StageDialog stage={editing === 'new' ? null : editing} onClose={() => setEditing(null)} />}
      {deleting && <DeleteStageDialog stage={deleting} stages={stages.data ?? []} onClose={() => setDeleting(null)} />}
    </Card>
  )
}

function StageDialog({ stage, onClose }: { stage: PipelineStage | null; onClose: () => void }) {
  const save = useSaveStage()
  const [name, setName] = useState(stage?.name ?? '')
  const [kind, setKind] = useState<StageKind>(stage?.kind ?? 'open')
  const [color, setColor] = useState<ColorToken>(stage?.color ?? 'slate')
  const [error, setError] = useState<string | null>(null)

  const submit = async () => {
    setError(null)
    if (!name.trim()) return setError('Informe o nome da etapa.')
    try {
      await save.mutateAsync({ id: stage?.id, name: name.trim(), kind, color })
      toast.success(stage ? 'Etapa atualizada' : 'Etapa criada')
      onClose()
    } catch (err) {
      setError(errorMessage(err))
    }
  }

  return (
    <Dialog open onClose={onClose} title={stage ? `Editar ${stage.name}` : 'Nova etapa'}
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button loading={save.isPending} onClick={submit}>Salvar</Button></>}>
      <div className="space-y-3">
        {error && <Alert tone="error">{error}</Alert>}
        <InputField label="Nome" value={name} onChange={(event) => setName(event.target.value)} maxLength={40} />
        <SelectField label="Tipo" value={kind} onChange={(event) => setKind(event.target.value as StageKind)}
          options={Object.entries(stageKindLabels).map(([value, label]) => ({ value, label }))}
          hint="Convertido = entregue ao vendedor; Descartado = desqualificado." />
        <ColorPicker value={color} onChange={setColor} />
      </div>
    </Dialog>
  )
}

function DeleteStageDialog({ stage, stages, onClose }: { stage: PipelineStage; stages: PipelineStage[]; onClose: () => void }) {
  const remove = useDeleteStage()
  const hasLeads = (stage.leads_count ?? 0) > 0
  const targets = stages.filter((item) => item.id !== stage.id && (item.kind !== 'lost' || stage.kind === 'lost'))
  const [moveTo, setMoveTo] = useState('')
  const [error, setError] = useState<string | null>(null)

  const confirm = async () => {
    setError(null)
    try {
      await remove.mutateAsync({ id: stage.id, move_to_id: moveTo || undefined })
      toast.success('Etapa excluída')
      onClose()
    } catch (err) {
      setError(errorMessage(err))
    }
  }

  return (
    <Dialog open onClose={onClose} title={`Excluir ${stage.name}?`}
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button variant="danger" disabled={hasLeads && !moveTo} loading={remove.isPending} onClick={confirm}>Excluir</Button></>}>
      <div className="space-y-3">
        {error && <Alert tone="error">{error}</Alert>}
        {hasLeads ? (
          <SelectField label={stage.leads_count === 1 ? 'Mover o lead para' : `Mover os ${stage.leads_count} leads para`} placeholder="Escolha a etapa" value={moveTo} onChange={(event) => setMoveTo(event.target.value)}
            options={targets.map((item) => ({ value: item.id, label: item.name }))} hint="A mudança fica no histórico de cada lead." />
        ) : (
          <p className="text-sm text-slate-600">Nenhum lead está nesta etapa.</p>
        )}
      </div>
    </Dialog>
  )
}

function ColorPicker({ value, onChange }: { value: ColorToken; onChange: (color: ColorToken) => void }) {
  return (
    <fieldset>
      <legend className="mb-1.5 text-sm font-medium text-slate-700">Cor</legend>
      <div className="flex flex-wrap gap-2">
        {colorOptions.map((option) => (
          <label key={option.value} className="cursor-pointer">
            <input type="radio" name="color" value={option.value} checked={value === option.value} onChange={() => onChange(option.value)} className="peer sr-only" />
            <span className={cn('block size-6 rounded-full ring-2 ring-transparent ring-offset-2 peer-checked:ring-slate-900 peer-focus-visible:ring-brand-600', colorClasses[option.value].dot)} title={option.value} />
            <span className="sr-only">{option.value}</span>
          </label>
        ))}
      </div>
    </fieldset>
  )
}

function TagsCard() {
  const tags = useTags()
  const [editing, setEditing] = useState<Tag | 'new' | null>(null)

  return (
    <Card>
      <CardHeader
        title="Tags"
        description="Etiquetas livres para empresas, contatos e leads. Também são criadas ao digitar um nome novo nos cadastros."
        actions={<Button size="sm" variant="secondary" onClick={() => setEditing('new')}><Plus className="size-4" aria-hidden="true" />Nova tag</Button>}
      />
      {tags.isPending ? (
        <PageLoader />
      ) : tags.data?.length === 0 ? (
        <EmptyState icon={Tags} title="Nenhuma tag ainda" />
      ) : (
        <ul className="divide-y divide-slate-100">
          {tags.data?.map((tag) => (
            <li key={tag.id} className="flex items-center gap-3 px-5 py-2.5">
              <span className="flex-1"><ColorBadge color={tag.color}>{tag.name}</ColorBadge></span>
              <span className="text-sm text-slate-500">{tag.usage_count ?? 0} {tag.usage_count === 1 ? 'uso' : 'usos'}</span>
              <Button size="sm" variant="ghost" onClick={() => setEditing(tag)}>Editar</Button>
            </li>
          ))}
        </ul>
      )}
      {editing && <TagDialog tag={editing === 'new' ? null : editing} onClose={() => setEditing(null)} />}
    </Card>
  )
}

function TagDialog({ tag, onClose }: { tag: Tag | null; onClose: () => void }) {
  const save = useSaveTag()
  const remove = useDeleteTag()
  const [name, setName] = useState(tag?.name ?? '')
  const [color, setColor] = useState<ColorToken>(tag?.color ?? 'slate')
  const [error, setError] = useState<string | null>(null)

  const run = async (action: () => Promise<unknown>, message: string) => {
    setError(null)
    try {
      await action()
      toast.success(message)
      onClose()
    } catch (err) {
      setError(errorMessage(err))
    }
  }

  return (
    <Dialog open onClose={onClose} title={tag ? `Editar ${tag.name}` : 'Nova tag'}
      description={tag && (tag.usage_count ?? 0) > 0 ? `Usada em ${tag.usage_count} registro(s). Excluir remove a tag de todos eles.` : undefined}
      footer={<>
        {tag && <Button variant="ghost" className="mr-auto text-red-700" loading={remove.isPending} onClick={() => run(() => remove.mutateAsync(tag.id), 'Tag excluída')}>Excluir</Button>}
        <Button variant="secondary" onClick={onClose}>Cancelar</Button>
        <Button loading={save.isPending} onClick={() => name.trim() ? run(() => save.mutateAsync({ id: tag?.id, name: name.trim(), color }), tag ? 'Tag atualizada' : 'Tag criada') : setError('Informe o nome.')}>Salvar</Button>
      </>}>
      <div className="space-y-3">
        {error && <Alert tone="error">{error}</Alert>}
        <InputField label="Nome" value={name} onChange={(event) => setName(event.target.value)} maxLength={40} />
        <ColorPicker value={color} onChange={setColor} />
      </div>
    </Dialog>
  )
}
