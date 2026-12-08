import { useState } from 'react'
import { useNavigate } from 'react-router'
import { Alert, Button, Dialog, InputField, SelectField, TextareaField } from '@/components/ui'
import { useCadences } from '@/features/cadences/api'
import { cadenceStatuses } from '@/features/cadences/labels'
import { ApiError } from '@/lib/api'
import type { Campaign } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useSaveCampaign } from './api'

/** Criar ou renomear campanha. A cadência só troca em rascunho; para iniciar, ela precisa estar ativa. */
export function CampaignFormDialog({ campaign, onClose }: { campaign: Campaign | null; onClose: () => void }) {
  const navigate = useNavigate()
  const save = useSaveCampaign()
  const cadences = useCadences()
  const [name, setName] = useState(campaign?.name ?? '')
  const [description, setDescription] = useState(campaign?.description ?? '')
  const [cadenceId, setCadenceId] = useState(campaign?.cadence.id ?? '')
  const [error, setError] = useState<string | null>(null)
  const canChangeCadence = !campaign || campaign.status === 'draft'
  const options = (cadences.data ?? []).filter((cadence) => cadence.status !== 'archived' || cadence.id === cadenceId)

  const submit = async () => {
    setError(null)
    if (!name.trim()) return setError('Informe o nome da campanha.')
    if (!cadenceId) return setError('Escolha a cadência.')
    try {
      const saved = await save.mutateAsync({
        id: campaign?.id, name: name.trim(), description: description.trim() || null,
        ...(canChangeCadence ? { cadence_id: cadenceId } : {}),
      })
      toast.success(campaign ? 'Campanha atualizada' : 'Campanha criada')
      onClose()
      if (!campaign) navigate(`/campanhas/${saved.id}`)
    } catch (err) {
      setError(err instanceof ApiError ? err.message : 'Erro inesperado. Tente novamente.')
    }
  }

  return (
    <Dialog open onClose={onClose} title={campaign ? `Editar ${campaign.name}` : 'Nova campanha'}
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button loading={save.isPending} onClick={submit}>Salvar</Button></>}>
      <div className="space-y-3">
        {error && <Alert tone="error">{error}</Alert>}
        <InputField label="Nome" maxLength={120} value={name} onChange={(event) => setName(event.target.value)} />
        <TextareaField label="Descrição" rows={2} maxLength={2000} value={description} onChange={(event) => setDescription(event.target.value)} />
        <SelectField label="Cadência" placeholder="Escolha a cadência" value={cadenceId} disabled={!canChangeCadence}
          hint={canChangeCadence ? 'Para iniciar a campanha, a cadência precisa estar ativa.' : 'A cadência não muda depois que a campanha começa.'}
          onChange={(event) => setCadenceId(event.target.value)}
          options={options.map((cadence) => ({ value: cadence.id, label: `${cadence.name} · ${cadenceStatuses[cadence.status].label}` }))} />
      </div>
    </Dialog>
  )
}
