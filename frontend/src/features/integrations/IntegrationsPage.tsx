import { useState } from 'react'
import { Mail, MessageCircle, Plug } from 'lucide-react'
import { Alert, Badge, Button, Card, CardHeader, Dialog, EmptyState, PageHeader, PageLoader } from '@/components/ui'
import { ApiError } from '@/lib/api'
import { formatDateTime } from '@/lib/format'
import type { ChannelAccount, ChannelKind } from '@/lib/types'
import { toast } from '@/stores/toast'
import { accountStatus, providerLabels, useChannelAccounts, useDeleteChannelAccount, useSyncTemplates, useTestChannelAccount } from './api'
import { EmailAccountDialog } from './EmailAccountDialog'
import { WhatsappAccountDialog } from './WhatsappAccountDialog'

const errorMessage = (error: unknown) => (error instanceof ApiError ? error.message : 'Erro inesperado. Tente novamente.')

type Editing = { channel: ChannelKind; account: ChannelAccount | null }

export function IntegrationsPage() {
  const accounts = useChannelAccounts()
  const [editing, setEditing] = useState<Editing | null>(null)
  const [deleting, setDeleting] = useState<ChannelAccount | null>(null)

  const sections: Array<{ channel: ChannelKind; title: string; description: string; icon: typeof Mail; empty: string }> = [
    { channel: 'email', title: 'E-mail', icon: Mail, empty: 'Nenhuma caixa de e-mail conectada',
      description: 'Caixas que enviam as cadências e respostas (SMTP) e leem respostas e devoluções (IMAP).' },
    { channel: 'whatsapp', title: 'WhatsApp', icon: MessageCircle, empty: 'Nenhum número de WhatsApp conectado',
      description: 'Números da API oficial do WhatsApp Business (Meta). Cadências usam modelos aprovados.' },
  ]

  return (
    <div className="space-y-6">
      <PageHeader
        title="Integrações"
        description="Contas de e-mail e WhatsApp usadas por cadências, campanhas e caixa de entrada."
        actions={<>
          <Button variant="secondary" onClick={() => setEditing({ channel: 'whatsapp', account: null })}>Conectar WhatsApp</Button>
          <Button onClick={() => setEditing({ channel: 'email', account: null })}>Nova caixa de e-mail</Button>
        </>}
      />
      {accounts.isPending ? <PageLoader /> : accounts.isError ? <Alert tone="error">{errorMessage(accounts.error)}</Alert> : (
        sections.map((section) => {
          const rows = accounts.data.filter((account) => account.channel === section.channel)
          return (
            <Card key={section.channel}>
              <CardHeader title={section.title} description={section.description} />
              {rows.length === 0 ? <EmptyState icon={section.channel === 'email' ? Mail : Plug} title={section.empty} /> : (
                <ul className="divide-y divide-slate-100">
                  {rows.map((account) => (
                    <AccountRow key={account.id} account={account} onEdit={() => setEditing({ channel: account.channel, account })}
                      onDelete={() => setDeleting(account)} />
                  ))}
                </ul>
              )}
            </Card>
          )
        })
      )}
      {editing?.channel === 'email' && <EmailAccountDialog account={editing.account} onClose={() => setEditing(null)} />}
      {editing?.channel === 'whatsapp' && <WhatsappAccountDialog account={editing.account} onClose={() => setEditing(null)} />}
      {deleting && <DeleteAccountDialog account={deleting} onClose={() => setDeleting(null)} />}
    </div>
  )
}

function AccountRow({ account, onEdit, onDelete }: { account: ChannelAccount; onEdit: () => void; onDelete: () => void }) {
  const test = useTestChannelAccount()
  const sync = useSyncTemplates()
  const status = accountStatus[account.status]
  const address = account.channel === 'email' ? account.settings.from_address : account.settings.display_phone

  const run = async (mutation: typeof test, success: string) => {
    try {
      const result = await mutation.mutateAsync(account.id)
      if (result.status === 'error') toast.error(result.status_message ?? 'A conexão falhou')
      else toast.success(success)
    } catch (err) {
      toast.error(errorMessage(err))
    }
  }

  return (
    <li className="px-5 py-4">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <div className="flex flex-wrap items-center gap-2">
            <h3 className="font-semibold text-slate-900">{account.name}</h3>
            <Badge tone={status.tone}>{status.label}</Badge>
            {account.default && <Badge tone="brand">Padrão</Badge>}
            {account.provider === 'sandbox' && <Badge tone="warning">Sandbox</Badge>}
          </div>
          <p className="mt-0.5 text-sm text-slate-500">
            {[address, providerLabels[account.provider], account.user ? `Caixa de ${account.user.name}` : null,
              account.channel === 'email' ? `até ${account.daily_limit} envios/dia` : `${account.settings.templates_count ?? 0} modelos`]
              .filter(Boolean).join(' · ')}
          </p>
          {account.status_message && <p className="mt-1 text-sm text-red-700">{account.status_message}</p>}
          {account.last_checked_at && <p className="mt-1 text-xs text-slate-400">Testada em {formatDateTime(account.last_checked_at)}</p>}
        </div>
        <div className="flex flex-wrap gap-1">
          <Button size="sm" variant="secondary" loading={test.isPending} aria-label={`Testar conexão de ${account.name}`}
            onClick={() => run(test, 'Conexão funcionando')}>Testar conexão</Button>
          {account.channel === 'whatsapp' && (
            <Button size="sm" variant="secondary" loading={sync.isPending} aria-label={`Sincronizar modelos de ${account.name}`}
              onClick={() => run(sync, 'Modelos sincronizados')}>Sincronizar modelos</Button>
          )}
          <Button size="sm" variant="ghost" aria-label={`Editar ${account.name}`} onClick={onEdit}>Editar</Button>
          <Button size="sm" variant="ghost" className="text-red-700" aria-label={`Excluir ${account.name}`} onClick={onDelete}>Excluir</Button>
        </div>
      </div>
    </li>
  )
}

function DeleteAccountDialog({ account, onClose }: { account: ChannelAccount; onClose: () => void }) {
  const remove = useDeleteChannelAccount()
  const [error, setError] = useState<string | null>(null)

  const confirm = async () => {
    try {
      await remove.mutateAsync(account.id)
      toast.success('Conta excluída')
      onClose()
    } catch (err) {
      setError(errorMessage(err))
    }
  }

  return (
    <Dialog open onClose={onClose} title={`Excluir ${account.name}?`}
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button variant="danger" loading={remove.isPending} onClick={confirm}>Excluir</Button></>}>
      <div className="space-y-3 text-sm text-slate-600">
        {error && <Alert tone="error">{error}</Alert>}
        <p>Mensagens na fila desta conta deixam de sair. As conversas e o histórico continuam.</p>
      </div>
    </Dialog>
  )
}
