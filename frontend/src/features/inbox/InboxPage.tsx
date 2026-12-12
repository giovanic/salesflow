import { useState } from 'react'
import { Link, useParams } from 'react-router'
import { Inbox } from 'lucide-react'
import { Alert, Badge, Card, EmptyState, PageHeader, PageLoader, Pagination } from '@/components/ui'
import { stepKinds } from '@/features/cadences/labels'
import { FilterSelect } from '@/features/crm/components/SearchInput'
import { cn } from '@/lib/cn'
import { formatRelative } from '@/lib/format'
import { useConversations, type InboxFilters } from './api'
import { ConversationThread } from './ConversationThread'

const PER_PAGE = 25

export function InboxPage() {
  const { id } = useParams()
  const [filters, setFilters] = useState<InboxFilters>({ scope: '', channel: '', status: 'open', unread: '' })
  const [page, setPage] = useState(1)
  const conversations = useConversations({ ...filters, page, per_page: PER_PAGE })
  const set = (key: keyof InboxFilters, value: string) => { setFilters((current) => ({ ...current, [key]: value })); setPage(1) }

  return (
    <div>
      <PageHeader title="Caixa de entrada" description="Respostas de e-mail e WhatsApp dos seus leads, em um só lugar." />
      <div className="grid gap-6 lg:grid-cols-[24rem_1fr]">
        <Card className={cn('flex flex-col lg:h-[calc(100vh-11rem)]', id && 'hidden lg:flex')}>
          <div className="flex flex-wrap gap-2 border-b border-slate-200 p-3">
            <FilterSelect label="De quem" value={filters.scope ?? ''} onChange={(value) => set('scope', value)}
              options={[{ value: '', label: 'Todas' }, { value: 'mine', label: 'Dos meus leads' }]} />
            <FilterSelect label="Canal" value={filters.channel ?? ''} onChange={(value) => set('channel', value)}
              options={[{ value: '', label: 'Todos os canais' }, { value: 'email', label: 'E-mail' }, { value: 'whatsapp', label: 'WhatsApp' }]} />
            <FilterSelect label="Situação" value={filters.status ?? ''} onChange={(value) => set('status', value)}
              options={[{ value: 'open', label: 'Abertas' }, { value: 'closed', label: 'Fechadas' }, { value: '', label: 'Todas' }]} />
            <label className="flex items-center gap-2 px-1 text-sm text-slate-700">
              <input type="checkbox" checked={filters.unread === '1'} onChange={(event) => set('unread', event.target.checked ? '1' : '')} />
              Só não lidas
            </label>
          </div>
          {conversations.isPending ? <PageLoader /> : conversations.isError ? (
            <div className="p-5"><Alert tone="error">Não foi possível carregar as conversas.</Alert></div>
          ) : conversations.data.data.length === 0 ? (
            <EmptyState icon={Inbox} title="Nenhuma conversa" description="As respostas dos contatos às cadências aparecem aqui." />
          ) : (
            <>
              <ul className="flex-1 divide-y divide-slate-100 overflow-y-auto">
                {conversations.data.data.map((conversation) => {
                  const unread = conversation.unread_count > 0
                  return (
                    <li key={conversation.id}>
                      <Link to={`/caixa-de-entrada/${conversation.id}`} aria-current={conversation.id === id ? 'page' : undefined}
                        className={cn('block px-4 py-3 text-sm hover:bg-slate-50', conversation.id === id && 'bg-brand-50/60', unread && 'bg-white')}>
                        <span className="flex items-center justify-between gap-2">
                          <span className={cn('truncate', unread ? 'font-semibold text-slate-900' : 'text-slate-700')}>{conversation.contact.name}</span>
                          <span className="shrink-0 text-xs text-slate-500">{conversation.last_message_at && formatRelative(conversation.last_message_at)}</span>
                        </span>
                        <span className="mt-0.5 flex items-center gap-2">
                          <span className="text-xs text-slate-500">{stepKinds[conversation.channel].label}</span>
                          {unread && <Badge tone="brand">{conversation.unread_count} {conversation.unread_count === 1 ? 'não lida' : 'não lidas'}</Badge>}
                        </span>
                        {conversation.preview && (
                          <span className={cn('mt-0.5 block truncate', unread ? 'text-slate-800' : 'text-slate-500')}>{conversation.preview}</span>
                        )}
                      </Link>
                    </li>
                  )
                })}
              </ul>
              <Pagination meta={conversations.data.meta.pagination} noun="conversas" onPage={setPage} />
            </>
          )}
        </Card>
        <Card className={cn('flex flex-col overflow-hidden lg:h-[calc(100vh-11rem)]', !id && 'hidden lg:flex')}>
          {id ? (
            <>
              <Link to="/caixa-de-entrada" className="px-5 pt-3 text-sm text-slate-500 hover:underline lg:hidden">← Conversas</Link>
              <ConversationThread id={id} />
            </>
          ) : (
            <p className="m-auto text-sm text-slate-500">Escolha uma conversa para ler.</p>
          )}
        </Card>
      </div>
    </div>
  )
}
