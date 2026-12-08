import { useState } from 'react'
import { Alert, Button, Dialog, SelectField } from '@/components/ui'
import { ApiError } from '@/lib/api'
import type { PersonRef } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useAddLeads, useCampaigns, usePreviewLeads } from './api'
import { campaignStatuses, skipReasons } from './labels'

const errorMessage = (error: unknown) => (error instanceof ApiError ? error.message : 'Erro inesperado. Tente novamente.')

/**
 * Inclui leads numa campanha (até 500). Escolher a campanha mostra a prévia: quantos entram e, recolhidos por
 * motivo, os que ficam de fora — pensado para 50 a 200 leads de uma vez.
 */
export function AddToCampaignDialog({ leads, onClose, onDone }: { leads: PersonRef[]; onClose: () => void; onDone?: () => void }) {
  const campaigns = useCampaigns({ per_page: 100 })
  const preview = usePreviewLeads()
  const add = useAddLeads()
  const [campaignId, setCampaignId] = useState('')
  const [error, setError] = useState<string | null>(null)
  const names = new Map(leads.map((lead) => [lead.id, lead.name]))
  const leadIds = leads.map((lead) => lead.id)
  const open = (campaigns.data?.data ?? []).filter((campaign) => campaign.status !== 'finished')
  const result = preview.data
  const chosen = open.find((campaign) => campaign.id === campaignId)

  const choose = (id: string) => {
    setCampaignId(id)
    setError(null)
    preview.reset()
    if (id) preview.mutate({ id, leadIds }, { onError: (err) => setError(errorMessage(err)) })
  }

  const submit = async () => {
    setError(null)
    try {
      const added = await add.mutateAsync({ id: campaignId, leadIds })
      toast.success(`${added.added} ${added.added === 1 ? 'lead adicionado' : 'leads adicionados'} à campanha`)
      onDone?.()
      onClose()
    } catch (err) {
      setError(errorMessage(err))
    }
  }

  const count = leads.length
  return (
    <Dialog open onClose={onClose} title={`Adicionar ${count} ${count === 1 ? 'lead' : 'leads'} a uma campanha`}
      footer={<>
        <Button variant="secondary" onClick={onClose}>Cancelar</Button>
        <Button disabled={!result || result.added === 0} loading={add.isPending} onClick={submit}>
          {result ? `Adicionar ${result.added} ${result.added === 1 ? 'lead' : 'leads'}` : 'Adicionar'}
        </Button>
      </>}>
      <div className="space-y-3">
        {error && <Alert tone="error">{error}</Alert>}
        <SelectField label="Campanha" placeholder="Escolha a campanha" value={campaignId} onChange={(event) => choose(event.target.value)}
          options={open.map((campaign) => ({ value: campaign.id, label: `${campaign.name} · ${campaignStatuses[campaign.status].label}` }))} />
        {campaigns.data && open.length === 0 && <Alert tone="info">Nenhuma campanha aberta. Crie uma em Campanhas.</Alert>}
        {preview.isPending && <p className="text-sm text-slate-500">Calculando…</p>}
        {result && (
          <div className="space-y-2">
            <p className="text-sm"><span className="font-semibold text-slate-900">{result.added} entram</span>
              {chosen?.status === 'draft' && <span className="text-slate-500"> · começam quando a campanha for iniciada</span>}
              {chosen?.status === 'running' && <span className="text-slate-500"> · o primeiro passo sai no próximo horário da janela</span>}
            </p>
            {Object.entries(result.skipped).map(([reason, ids]) => (
              <details key={reason} className="rounded-lg text-sm ring-1 ring-slate-200">
                <summary className="cursor-pointer px-3 py-2 text-slate-700">{(skipReasons[reason] ?? ((n: number) => `${n} · ${reason}`))(ids.length)}</summary>
                <ul className="max-h-40 overflow-y-auto border-t border-slate-100 px-3 py-2 text-slate-600">
                  {ids.map((id) => <li key={id}>{names.get(id) ?? id}</li>)}
                </ul>
              </details>
            ))}
          </div>
        )}
      </div>
    </Dialog>
  )
}
