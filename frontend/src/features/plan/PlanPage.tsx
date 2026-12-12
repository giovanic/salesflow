import { useQuery } from '@tanstack/react-query'
import { Alert, Badge, Card, CardHeader, PageLoader, Table, Td, Th } from '@/components/ui'
import { UsageBar } from '@/components/UsageBar'
import { api } from '@/lib/api'
import type { Plan, PlanLimit, PlanUsage } from '@/lib/types'

const limits: Array<{ key: PlanLimit; label: string; unit: string; hint: string }> = [
  { key: 'members', label: 'Pessoas', unit: 'pessoas', hint: 'Membros ativos e convites pendentes.' },
  { key: 'leads', label: 'Leads', unit: 'leads', hint: 'Todos os leads da organização.' },
  { key: 'campaigns', label: 'Campanhas', unit: 'campanhas', hint: 'Em andamento ou pausadas. Rascunhos e encerradas não contam.' },
  { key: 'messages', label: 'Mensagens por mês', unit: 'mensagens', hint: 'E-mails e WhatsApps deste mês. No limite, as cadências esperam; responder conversas continua liberado.' },
  { key: 'integrations', label: 'Integrações', unit: 'integrações', hint: 'Contas de e-mail e WhatsApp conectadas.' },
  { key: 'ai_credits', label: 'Créditos de IA por mês', unit: 'créditos', hint: 'Gastos neste mês. O limite do mês pode ser menor, em Inteligência artificial.' },
]
const number = new Intl.NumberFormat('pt-BR', { maximumFractionDigits: 1 })
const price = (plan: Plan) => {
  if (plan.price !== null) return `R$ ${number.format(plan.price)}/mês`
  return plan.key === 'pilot' ? 'Sem custo' : 'Sob consulta'
}

/** Plano da organização, quanto já foi usado e os outros planos. Trocar de plano é com o time do SalesFlow. */
export function PlanPage() {
  const plan = useQuery({ queryKey: ['plan'], queryFn: () => api.get<PlanUsage>('/plan') })
  if (plan.isPending) return <PageLoader />
  if (plan.isError) return <Alert tone="error">Não foi possível carregar o plano.</Alert>
  const { current, usage, plans } = plan.data

  return (
    <div className="space-y-6">
      <Card>
        <CardHeader title={`Plano ${current.label}`} description="No limite, só convites, leads, campanhas e integrações novos param. O que já existe continua funcionando." />
        <div className="grid gap-x-8 gap-y-5 p-5 md:grid-cols-2">
          {limits.map(({ key, label, unit, hint }) => {
            const limit = current[key]
            return (
              <div key={key} className="space-y-1">
                <p className="text-sm font-medium text-slate-900">{label}</p>
                {limit === null ? <p className="text-sm text-slate-700 tabular-nums">{number.format(usage[key])} {unit}, sem limite no plano</p>
                  : <UsageBar used={usage[key]} limit={limit} unit={unit} />}
                <p className="text-xs text-slate-500">{hint}</p>
              </div>
            )
          })}
        </div>
      </Card>

      <Card>
        <CardHeader title="Planos" description="Para mudar de plano, fale com o time do SalesFlow." />
        <Table>
          <thead className="bg-slate-50">
            <tr>
              <Th><span className="sr-only">Limite</span></Th>
              {plans.map((item) => (
                <Th key={item.key} className="text-right">{item.label}{item.key === current.key && <> <Badge tone="brand">Seu plano</Badge></>}</Th>
              ))}
            </tr>
          </thead>
          <tbody className="divide-y divide-slate-100">
            <tr>
              <Td className="font-medium text-slate-900">Preço</Td>
              {plans.map((item) => <Td key={item.key} className="text-right font-medium text-slate-900">{price(item)}</Td>)}
            </tr>
            {limits.map(({ key, label }) => (
              <tr key={key}>
                <Td>{label}</Td>
                {plans.map((item) => <Td key={item.key} className="text-right tabular-nums">{item[key] === null ? 'Sem limite' : number.format(item[key])}</Td>)}
              </tr>
            ))}
          </tbody>
        </Table>
      </Card>
    </div>
  )
}
