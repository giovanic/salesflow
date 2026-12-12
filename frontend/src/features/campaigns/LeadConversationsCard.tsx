import { Link } from 'react-router'
import { Badge, Card, CardHeader } from '@/components/ui'
import { stepKinds } from '@/features/cadences/labels'
import { formatRelative } from '@/lib/format'
import { useContactConversations } from './api'

/** Bloco "Conversas" da ficha do lead: as conversas do contato, com o trecho da última mensagem; abre na caixa de entrada. */
export function LeadConversationsCard({ contactId }: { contactId: string }) {
  const conversations = useContactConversations(contactId)
  const list = conversations.data?.data ?? []

  return (
    <Card>
      <CardHeader title="Conversas" />
      {list.length === 0 ? (
        <p className="px-5 py-4 text-sm text-slate-500">{conversations.isPending ? 'Carregando…' : 'Nenhuma mensagem trocada ainda.'}</p>
      ) : (
        <ul className="divide-y divide-slate-100">
          {list.map((conversation) => (
            <li key={conversation.id}>
              <Link to={`/caixa-de-entrada/${conversation.id}`} className="block px-5 py-3 text-sm hover:bg-slate-50">
                <span className="flex items-center justify-between gap-2">
                  <span className="font-medium text-slate-900">{stepKinds[conversation.channel].label}</span>
                  <span className="flex items-center gap-2 text-xs text-slate-500">
                    {conversation.unread_count > 0 && <Badge tone="brand">{conversation.unread_count} {conversation.unread_count === 1 ? 'não lida' : 'não lidas'}</Badge>}
                    {conversation.last_message_at && formatRelative(conversation.last_message_at)}
                  </span>
                </span>
                {conversation.preview && <span className="mt-0.5 block truncate text-slate-500">{conversation.preview}</span>}
              </Link>
            </li>
          ))}
        </ul>
      )}
    </Card>
  )
}
