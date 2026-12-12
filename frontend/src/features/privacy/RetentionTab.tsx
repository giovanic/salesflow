import { useState, type FormEvent } from 'react'
import { Alert, Button, Card, CardHeader, InputField, PageLoader, Table, Td, Th } from '@/components/ui'
import { ApiError } from '@/lib/api'
import type { RetentionSettings } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useRetentionSettings, useUpdateRetention } from './api'

const errorMessage = (error: unknown) => (error instanceof ApiError ? error.message : 'Erro inesperado. Tente novamente.')
const plural = (count: number, one: string, many: string) => `${count.toLocaleString('pt-BR')} ${count === 1 ? one : many}`

/** Por quanto tempo cada dado fica guardado. O que vence é apagado sozinho, todo dia de madrugada. */
export function RetentionTab() {
  const settings = useRetentionSettings()

  return (
    <div className="space-y-6">
      <Card>
        <CardHeader title="Prazos que a organização define" description="O que passa do prazo é apagado sozinho, uma vez por dia, de madrugada." />
        {settings.isPending ? (
          <PageLoader />
        ) : settings.isError ? (
          <div className="p-5"><Alert tone="error">{errorMessage(settings.error)}</Alert></div>
        ) : (
          <RetentionForm key={[settings.data.ai_results_days, settings.data.message_bodies_months, settings.data.inactive_contacts_months].join('-')} settings={settings.data} />
        )}
      </Card>
      {settings.data && (
        <Card>
          <CardHeader title="Prazos fixos" description="Valem para todas as organizações." />
          <Table>
            <thead className="bg-slate-50"><tr><Th>Dado</Th><Th>Fica guardado por</Th></tr></thead>
            <tbody className="divide-y divide-slate-100">
              {settings.data.fixed.map((item) => <tr key={item.key}><Td>{item.label}</Td><Td>{item.period}</Td></tr>)}
            </tbody>
          </Table>
        </Card>
      )}
    </div>
  )
}

const inRange = (value: string, min: number, max: number) => /^\d+$/.test(value) && Number(value) >= min && Number(value) <= max

function RetentionForm({ settings }: { settings: RetentionSettings }) {
  const update = useUpdateRetention()
  const [aiDays, setAiDays] = useState(String(settings.ai_results_days))
  const [messagesOn, setMessagesOn] = useState(settings.message_bodies_months !== null)
  const [messages, setMessages] = useState(String(settings.message_bodies_months ?? 24))
  const [contactsOn, setContactsOn] = useState(settings.inactive_contacts_months !== null)
  const [contacts, setContacts] = useState(String(settings.inactive_contacts_months ?? 24))
  const [accepted, setAccepted] = useState(false)

  const valid = inRange(aiDays, 30, 365) && (!messagesOn || inRange(messages, 6, 60)) && (!contactsOn || inRange(contacts, 12, 60))
  const saved = settings.inactive_contacts_months
  // Ligar ou encurtar o prazo anonimiza mais gente: pede a confirmação.
  const confirming = contactsOn && (saved === null || Number(contacts) < saved)
  const draft = { ai_results_days: aiDays, message_bodies_months: messagesOn ? messages : '', inactive_contacts_months: contactsOn ? contacts : '' }
  const preview = useRetentionSettings(valid ? draft : undefined).data?.preview ?? settings.preview

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    try {
      await update.mutateAsync({
        ai_results_days: Number(aiDays), message_bodies_months: messagesOn ? Number(messages) : null,
        inactive_contacts_months: contactsOn ? Number(contacts) : null, ...(confirming && accepted ? { accept: true as const } : {}),
      })
      toast.success('Prazos de retenção salvos')
    } catch {
      // a mensagem vem de update.error
    }
  }

  return (
    <form onSubmit={submit} noValidate className="space-y-6 p-5">
      {update.isError && <Alert tone="error">{errorMessage(update.error)}</Alert>}

      <div className="grid gap-2 sm:grid-cols-[1fr_12rem] sm:items-start">
        <div>
          <p className="text-sm font-medium text-slate-900">Resultados da IA</p>
          <p className="text-sm text-slate-500">Textos gerados pelo Copilot e comentários de avaliação. O consumo continua nos relatórios.</p>
          <p className="mt-1 text-xs text-slate-500">Hoje, {plural(preview.ai_results ?? 0, 'pedido seria limpo', 'pedidos seriam limpos')}.</p>
        </div>
        <InputField label="Dias" type="number" min={30} max={365} value={aiDays} hint="De 30 a 365 dias"
          error={inRange(aiDays, 30, 365) ? undefined : 'De 30 a 365 dias'} onChange={(event) => setAiDays(event.target.value)} />
      </div>

      <div className="grid gap-2 sm:grid-cols-[1fr_12rem] sm:items-start">
        <div>
          <label className="flex items-center gap-2 text-sm font-medium text-slate-900">
            <input type="checkbox" className="rounded border-slate-300 text-brand-600" checked={messagesOn} onChange={(event) => setMessagesOn(event.target.checked)} />
            Apagar o texto de conversas encerradas
          </label>
          <p className="text-sm text-slate-500">Só conversas encerradas e sem mensagem nova no prazo. Datas e situação ficam.</p>
          {messagesOn && <p className="mt-1 text-xs text-slate-500">Hoje, {plural(preview.message_bodies ?? 0, 'mensagem seria apagada', 'mensagens seriam apagadas')}.</p>}
        </div>
        {messagesOn && (
          <InputField label="Meses sem mensagem" type="number" min={6} max={60} value={messages} hint="De 6 a 60 meses"
            error={inRange(messages, 6, 60) ? undefined : 'De 6 a 60 meses'} onChange={(event) => setMessages(event.target.value)} />
        )}
      </div>

      <div className="grid gap-2 sm:grid-cols-[1fr_12rem] sm:items-start">
        <div>
          <label className="flex items-center gap-2 text-sm font-medium text-slate-900">
            <input type="checkbox" className="rounded border-slate-300 text-brand-600" checked={contactsOn}
              onChange={(event) => { setContactsOn(event.target.checked); setAccepted(false) }} />
            Anonimizar contatos parados
          </label>
          <p className="text-sm text-slate-500">Contatos sem lead em andamento e sem atividade, mensagem, reunião ou edição no prazo. Contratos e obrigações legais ficam de fora.</p>
          {contactsOn && <p className="mt-1 text-xs font-medium text-slate-700">Hoje, {plural(preview.inactive_contacts ?? 0, 'contato seria anonimizado', 'contatos seriam anonimizados')}.</p>}
        </div>
        {contactsOn && (
          <InputField label="Meses parado" type="number" min={12} max={60} value={contacts} hint="De 12 a 60 meses"
            error={inRange(contacts, 12, 60) ? undefined : 'De 12 a 60 meses'} onChange={(event) => setContacts(event.target.value)} />
        )}
      </div>

      {confirming && (
        <div className="space-y-3 rounded-lg bg-slate-50 p-4 text-sm text-slate-700 ring-1 ring-slate-200">
          <p>A anonimização <strong>não pode ser desfeita</strong>: nome, e-mail, telefone, notas e mensagens desses contatos são apagados para sempre, a partir da próxima madrugada.</p>
          <label className="flex items-start gap-2">
            <input type="checkbox" className="mt-0.5 rounded border-slate-300 text-brand-600" checked={accepted} onChange={(event) => setAccepted(event.target.checked)} />
            Entendi e quero anonimizar os contatos parados automaticamente.
          </label>
        </div>
      )}

      <div className="flex justify-end">
        <Button type="submit" disabled={!valid || (confirming && !accepted)} loading={update.isPending}>Salvar</Button>
      </div>
    </form>
  )
}
