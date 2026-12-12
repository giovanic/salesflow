import { useState, type FormEvent } from 'react'
import { ShieldCheck } from 'lucide-react'
import { Alert, Button, Card, CardHeader, Dialog, EmptyState, InputField, PageLoader, SelectField, Table, Td, TextareaField, Th } from '@/components/ui'
import { ApiError } from '@/lib/api'
import { formatDateTime } from '@/lib/format'
import type { ConsentChannel, Suppression } from '@/lib/types'
import { toast } from '@/stores/toast'
import { channelLabels, suppressionReasons, useAddSuppression, useRemoveSuppression, useSuppressions } from './api'

const errorMessage = (error: unknown) => (error instanceof ApiError ? error.message : 'Erro inesperado. Tente novamente.')

/** Lista de descadastros (LGPD): ninguém nela recebe mensagem pelo canal, nem se for reimportado. */
export function SuppressionsTab() {
  const [page, setPage] = useState(1)
  const [query, setQuery] = useState('')
  const suppressions = useSuppressions({ q: query.trim() || undefined, page })
  const [removing, setRemoving] = useState<Suppression | null>(null)
  const pagination = suppressions.data?.meta.pagination

  return (
    <div className="space-y-6">
      <Card>
        <CardHeader title="Descadastros"
          description="Endereços que não recebem mensagens pelo canal. Descadastros pelo link, bounces e pedidos pelo WhatsApp entram sozinhos." />
        <AddSuppressionForm />
      </Card>

      <Card>
        <div className="border-b border-slate-200 px-5 py-3">
          <InputField label="Buscar endereço" type="search" value={query}
            onChange={(event) => { setQuery(event.target.value); setPage(1) }} />
        </div>
        {suppressions.isPending ? (
          <PageLoader />
        ) : suppressions.isError ? (
          <div className="p-5"><Alert tone="error">Não foi possível carregar os descadastros.</Alert></div>
        ) : suppressions.data.data.length === 0 ? (
          <EmptyState icon={ShieldCheck} title="Nenhum descadastro" />
        ) : (
          <>
            <Table>
              <thead className="bg-slate-50"><tr><Th>Quando</Th><Th>Canal</Th><Th>Endereço</Th><Th>Motivo</Th><Th>Por</Th><Th><span className="sr-only">Ações</span></Th></tr></thead>
              <tbody className="divide-y divide-slate-100">
                {suppressions.data.data.map((suppression) => (
                  <tr key={suppression.id}>
                    <Td>{formatDateTime(suppression.created_at)}</Td>
                    <Td>{channelLabels[suppression.channel]}</Td>
                    <Td className="whitespace-normal font-medium text-slate-900">
                      {suppression.address ?? <span className="font-normal text-slate-500">Endereço removido (titular anonimizado)</span>}
                    </Td>
                    <Td className="whitespace-normal">
                      {suppressionReasons[suppression.reason]}
                      {suppression.notes && <span className="block text-xs text-slate-500">{suppression.notes}</span>}
                    </Td>
                    <Td className="whitespace-normal">{suppression.created_by?.name ?? 'Automático'}</Td>
                    <Td className="text-right">
                      {suppression.address && <Button size="sm" variant="ghost" className="text-red-700" aria-label={`Remover ${suppression.address}`}
                        onClick={() => setRemoving(suppression)}>Remover</Button>}
                    </Td>
                  </tr>
                ))}
              </tbody>
            </Table>
            {pagination && pagination.total_pages > 1 && (
              <div className="flex justify-end gap-2 border-t border-slate-200 px-5 py-3">
                <Button size="sm" variant="secondary" disabled={page <= 1} onClick={() => setPage(page - 1)}>Anterior</Button>
                <Button size="sm" variant="secondary" disabled={page >= pagination.total_pages} onClick={() => setPage(page + 1)}>Próxima</Button>
              </div>
            )}
          </>
        )}
      </Card>
      {removing && <RemoveSuppressionDialog suppression={removing} onClose={() => setRemoving(null)} />}
    </div>
  )
}

function AddSuppressionForm() {
  const add = useAddSuppression()
  const [channel, setChannel] = useState<ConsentChannel>('email')
  const [address, setAddress] = useState('')
  const [notes, setNotes] = useState('')
  const [error, setError] = useState<string | null>(null)

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    setError(null)
    if (!address.trim()) return setError('Informe o endereço.')
    try {
      await add.mutateAsync({ channel, address: address.trim(), notes: notes.trim() || null })
      toast.success('Endereço incluído na lista de descadastros')
      setAddress('')
      setNotes('')
    } catch (err) {
      setError(errorMessage(err))
    }
  }

  return (
    <form onSubmit={submit} className="space-y-3 px-5 py-4">
      {error && <Alert tone="error">{error}</Alert>}
      <div className="grid gap-3 sm:grid-cols-[10rem_1fr_1fr_auto] sm:items-end">
        <SelectField label="Canal" value={channel} onChange={(event) => setChannel(event.target.value as ConsentChannel)}
          options={Object.entries(channelLabels).map(([value, label]) => ({ value, label }))} />
        <InputField label="Endereço" placeholder={channel === 'email' ? 'nome@empresa.com.br' : '+55 11 98888-7777'}
          value={address} onChange={(event) => setAddress(event.target.value)} />
        <InputField label="Observação" value={notes} maxLength={300} onChange={(event) => setNotes(event.target.value)} />
        <Button type="submit" loading={add.isPending}>Adicionar</Button>
      </div>
    </form>
  )
}

function RemoveSuppressionDialog({ suppression, onClose }: { suppression: Suppression; onClose: () => void }) {
  const remove = useRemoveSuppression()
  const [reason, setReason] = useState('')
  const [error, setError] = useState<string | null>(null)

  const confirm = async () => {
    setError(null)
    if (!reason.trim()) return setError('Informe o motivo da remoção.')
    try {
      await remove.mutateAsync({ id: suppression.id, reason: reason.trim() })
      toast.success('Endereço removido da lista')
      onClose()
    } catch (err) {
      setError(errorMessage(err))
    }
  }

  return (
    <Dialog open onClose={onClose} title={`Remover ${suppression.address}?`}
      description="O endereço volta a poder receber mensagens. A remoção e o motivo ficam na auditoria."
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button variant="danger" loading={remove.isPending} onClick={confirm}>Remover</Button></>}>
      <div className="space-y-3">
        {error && <Alert tone="error">{error}</Alert>}
        <TextareaField label="Motivo" rows={2} maxLength={300} value={reason} onChange={(event) => setReason(event.target.value)} />
      </div>
    </Dialog>
  )
}
