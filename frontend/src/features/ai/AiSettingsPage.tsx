import { useState, type FormEvent } from 'react'
import { Alert, Button, Card, CardHeader, InputField, PageLoader } from '@/components/ui'
import { ApiError } from '@/lib/api'
import { formatDateTime } from '@/lib/format'
import { toast } from '@/stores/toast'
import { useAiSettings, useAiUsage, useUpdateAiSettings } from './api'
import type { AiSettings } from './types'
import { UsageReport } from './UsageTab'

const errorMessage = (error: unknown) => (error instanceof ApiError ? error.message : 'Erro inesperado. Tente novamente.')

/** Liga e desliga a IA (com aceite do aviso de dados), define os limites e mostra o consumo do mês. */
export function AiSettingsPage() {
  const settings = useAiSettings()
  const usage = useAiUsage()

  return (
    <div className="space-y-6">
      <Card>
        <CardHeader title="Inteligência artificial"
          description="O AI Copilot sugere; uma pessoa confere e decide. A IA nunca altera dados sozinha." />
        {settings.isPending ? (
          <PageLoader />
        ) : settings.isError ? (
          <div className="p-5"><Alert tone="error">{errorMessage(settings.error)}</Alert></div>
        ) : (
          <SettingsForm key={String(settings.dataUpdatedAt)} settings={settings.data} />
        )}
      </Card>
      {usage.data && (
        <div className="space-y-6">
          <h2 className="text-base font-semibold text-slate-900">Consumo do mês</h2>
          <UsageReport usage={usage.data} />
        </div>
      )}
    </div>
  )
}

function SettingsForm({ settings }: { settings: AiSettings }) {
  const update = useUpdateAiSettings()
  const [enabled, setEnabled] = useState(settings.enabled)
  const [accepted, setAccepted] = useState(false)
  const [monthlyLimit, setMonthlyLimit] = useState(String(settings.monthly_credit_limit))
  const [dailyLimit, setDailyLimit] = useState(String(settings.user_daily_limit))
  const turningOn = enabled && !settings.enabled

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    try {
      await update.mutateAsync({
        enabled,
        ...(turningOn ? { accept_terms: true } : {}),
        monthly_credit_limit: Number(monthlyLimit),
        user_daily_limit: Number(dailyLimit),
      })
      toast.success('Configuração da IA salva.')
    } catch {
      // a mensagem vem de update.error
    }
  }

  return (
    <form onSubmit={submit} className="space-y-4 p-5">
      {update.isError && <Alert tone="error">{errorMessage(update.error)}</Alert>}

      <label className="flex items-center gap-2 text-sm font-medium text-slate-900">
        <input type="checkbox" className="rounded border-slate-300 text-brand-600" checked={enabled}
          onChange={(event) => { setEnabled(event.target.checked); setAccepted(false) }} />
        Ligar o AI Copilot
      </label>
      {settings.enabled && settings.enabled_at && (
        <p className="text-xs text-slate-500">
          Ligada em {formatDateTime(settings.enabled_at)}{settings.enabled_by && ` por ${settings.enabled_by.name}`} · provedor {settings.provider}, modelo {settings.model}
        </p>
      )}

      {turningOn && (
        <div className="space-y-3 rounded-lg bg-slate-50 p-4 text-sm text-slate-700 ring-1 ring-slate-200">
          <p>
            Os pedidos à IA são processados pela Anthropic (EUA). Vai para o provedor só o necessário para cada pedido:
            nome, cargo, empresa, etapa, notas, atividades e mensagens do registro em questão. <strong>Não</strong> são
            enviados e-mail, telefone, LinkedIn nem CPF/CNPJ. Os resultados ficam gravados no SalesFlow.
          </p>
          <label className="flex items-start gap-2">
            <input type="checkbox" className="mt-0.5 rounded border-slate-300 text-brand-600" checked={accepted}
              onChange={(event) => setAccepted(event.target.checked)} />
            Li e aceito o envio desses dados ao provedor de IA.
          </label>
        </div>
      )}

      <div className="grid gap-4 sm:grid-cols-2">
        <InputField label="Limite mensal (créditos)" type="number" min={1} value={monthlyLimit} required
          hint={`Até ${settings.monthly_credit_max} créditos por mês no seu plano.`} onChange={(event) => setMonthlyLimit(event.target.value)} />
        <InputField label="Pedidos por pessoa por dia" type="number" min={1} value={dailyLimit} required
          onChange={(event) => setDailyLimit(event.target.value)} />
      </div>

      <div className="flex justify-end">
        <Button type="submit" disabled={(turningOn && !accepted) || update.isPending}>Salvar</Button>
      </div>
    </form>
  )
}
