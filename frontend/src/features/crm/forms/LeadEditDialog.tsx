import { useState, type FormEvent } from 'react'
import { Alert, Button, Dialog, InputField, TextareaField } from '@/components/ui'
import { ApiError } from '@/lib/api'
import type { Lead } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useSaveLead } from '../api'
import { TagInput } from '../components/TagInput'

export function LeadEditDialog({ lead, onClose }: { lead: Lead; onClose: () => void }) {
  const save = useSaveLead()
  const [value, setValue] = useState(lead.estimated_value?.toString() ?? '')
  const [source, setSource] = useState(lead.source ?? '')
  const [notes, setNotes] = useState(lead.notes ?? '')
  const [tags, setTags] = useState(lead.tags.map((tag) => tag.name))
  const [error, setError] = useState<string | null>(null)

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    setError(null)
    try {
      await save.mutateAsync({
        id: lead.id, estimated_value: value === '' ? null : Number(value), source: source.trim() || null,
        notes: notes.trim() || null, tags,
      })
      toast.success('Lead atualizado')
      onClose()
    } catch (err) {
      setError(err instanceof ApiError ? err.message : 'Erro inesperado.')
    }
  }

  return (
    <Dialog open onClose={onClose} title="Editar lead"
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button type="submit" form="lead-edit-form" loading={save.isPending}>Salvar</Button></>}>
      <form id="lead-edit-form" onSubmit={submit} className="space-y-3" noValidate>
        {error && <Alert tone="error">{error}</Alert>}
        <div className="grid gap-3 sm:grid-cols-2">
          <InputField label="Valor estimado (R$)" type="number" min={0} step="0.01" value={value} onChange={(e) => setValue(e.target.value)} />
          <InputField label="Origem" value={source} onChange={(e) => setSource(e.target.value)} />
        </div>
        <TagInput value={tags} onChange={setTags} />
        <TextareaField label="Observações" value={notes} onChange={(e) => setNotes(e.target.value)} />
      </form>
    </Dialog>
  )
}
