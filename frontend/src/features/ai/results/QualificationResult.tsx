import { Badge, Button, Table, Td, Th } from '@/components/ui'
import { useCreateActivity } from '@/features/crm/api'
import { aiErrorFromException } from '../errors'
import { toast } from '@/stores/toast'
import { useAiApplied } from '../api'
import type { AiRequest, Qualification } from '../types'
import { List } from './LeadSummaryResult'

const criteria = { orcamento: 'Orçamento', autoridade: 'Autoridade', necessidade: 'Necessidade', prazo: 'Prazo' } as const
const situations = {
  atende: { label: 'Atende', tone: 'success' }, parcial: { label: 'Parcial', tone: 'warning' },
  nao_atende: { label: 'Não atende', tone: 'danger' }, desconhecido: { label: 'Sem informação', tone: 'neutral' },
} as const

export function QualificationResult({ result, request, leadId, canLog }: {
  result: Qualification
  request: AiRequest<Qualification>
  leadId: string
  canLog: boolean
}) {
  const create = useCreateActivity()
  const applied = useAiApplied()

  const register = async () => {
    const lines = result.criterios.map((item) => `${criteria[item.criterio]}: ${situations[item.situacao].label} — ${item.evidencia}`)
    try {
      await applied.mutateAsync({ id: request.id, applied_action: 'note' })
      await create.mutateAsync({ lead_id: leadId, kind: 'note', subject: 'Qualificação (IA)', body: `Nota ${result.nota}/100. ${result.resumo}\n\n${lines.join('\n')}` })
      toast.success('Qualificação registrada como nota')
    } catch (err) {
      toast.error(aiErrorFromException(err))
    }
  }

  return (
    <div className="space-y-3 text-sm">
      <div className="flex items-start justify-between gap-3">
        <p className="text-slate-700">{result.resumo}</p>
        <span className="shrink-0 text-lg font-semibold text-slate-900 tabular-nums" aria-label="Nota">{result.nota}<span className="text-xs text-slate-400">/100</span></span>
      </div>
      <div className="-mx-5">
        <Table>
          <thead><tr><Th>Critério</Th><Th>Situação</Th><Th>Evidência</Th></tr></thead>
          <tbody className="divide-y divide-slate-100">
            {result.criterios.map((item) => (
              <tr key={item.criterio}>
                <Td>{criteria[item.criterio]}</Td>
                <Td><Badge tone={situations[item.situacao].tone}>{situations[item.situacao].label}</Badge></Td>
                <Td className="whitespace-normal">{item.evidencia}</Td>
              </tr>
            ))}
          </tbody>
        </Table>
      </div>
      <List title="Perguntas para a próxima conversa" items={result.perguntas} />
      {canLog && <Button size="sm" variant="secondary" loading={create.isPending} onClick={() => void register()}>Registrar como nota</Button>}
    </div>
  )
}
