import { useMutation, useQueryClient } from '@tanstack/react-query'
import { Badge, Card, CardHeader } from '@/components/ui'
import { channelLabels } from '@/features/privacy/api'
import { api, ApiError } from '@/lib/api'
import { formatDate } from '@/lib/format'
import type { ConsentChannel, Contact, ContactConsent } from '@/lib/types'
import { toast } from '@/stores/toast'

const CHANNELS: ConsentChannel[] = ['email', 'whatsapp', 'phone']

const statusBadge = (consent: ContactConsent | null) =>
  consent?.status === 'opted_in' ? <Badge tone="success">Aceita</Badge>
    : consent?.status === 'opted_out' ? <Badge tone="danger">Não aceita</Badge>
      : <Badge>Não informado</Badge>

/** Consentimento por canal (LGPD). WhatsApp só recebe mensagens com consentimento registrado. */
export function ContactConsentCard({ contact, canEdit }: { contact: Contact; canEdit: boolean }) {
  const queryClient = useQueryClient()
  const record = useMutation({
    mutationFn: ({ channel, status }: { channel: ConsentChannel; status: ContactConsent['status'] }) =>
      api.put<ContactConsent>(`/contacts/${contact.id}/consents/${channel}`, { status, source: 'Registro manual' }),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ['contact', contact.id] }),
  })

  const change = async (channel: ConsentChannel, status: string) => {
    if (status !== 'opted_in' && status !== 'opted_out') return
    try {
      await record.mutateAsync({ channel, status })
      toast.success('Consentimento registrado')
    } catch (err) {
      toast.error(err instanceof ApiError ? err.message : 'Erro inesperado. Tente novamente.')
    }
  }

  return (
    <Card>
      <CardHeader title="Consentimento" description="O WhatsApp só recebe mensagens com consentimento registrado." />
      <ul className="divide-y divide-slate-100">
        {CHANNELS.map((channel) => {
          const consent = contact.consents?.[channel] ?? null
          return (
            <li key={channel} className="flex items-center justify-between gap-3 px-5 py-3 text-sm">
              <div>
                <div className="flex flex-wrap items-center gap-2">
                  <span className="font-medium text-slate-900">{channelLabels[channel]}</span>
                  {statusBadge(consent)}
                  {contact.suppressed?.[channel] && <Badge tone="danger">Descadastrado</Badge>}
                </div>
                {consent && <p className="mt-0.5 text-xs text-slate-500">{consent.source} · {formatDate(consent.recorded_at)}</p>}
              </div>
              {canEdit && (
                <select aria-label={`Consentimento de ${channelLabels[channel]}`} value={consent?.status ?? ''}
                  disabled={record.isPending} onChange={(event) => change(channel, event.target.value)}
                  className="rounded-lg border-0 py-1.5 pr-8 pl-3 text-sm ring-1 ring-slate-300 ring-inset focus:ring-2 focus:ring-brand-600">
                  <option value="" disabled>Registrar…</option>
                  <option value="opted_in">Aceita</option>
                  <option value="opted_out">Não aceita</option>
                </select>
              )}
            </li>
          )
        })}
      </ul>
    </Card>
  )
}
