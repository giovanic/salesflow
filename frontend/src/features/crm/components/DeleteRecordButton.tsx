import { useState } from 'react'
import { useNavigate } from 'react-router'
import { Alert, Button, Dialog } from '@/components/ui'
import { ApiError } from '@/lib/api'
import { toast } from '@/stores/toast'
import { useDeleteRecord } from '../api'

/** Exclusão com confirmação. O backend recusa (e explica) quando há leads vinculados. */
export function DeleteRecordButton({ resource, id, name, redirectTo, warning }: {
  resource: 'companies' | 'contacts' | 'leads'
  id: string
  name: string
  redirectTo: string
  warning: string
}) {
  const [open, setOpen] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const remove = useDeleteRecord(resource)
  const navigate = useNavigate()

  const confirm = async () => {
    setError(null)
    try {
      await remove.mutateAsync(id)
      toast.success(`${name} excluído(a)`)
      navigate(redirectTo, { replace: true })
    } catch (err) {
      setError(err instanceof ApiError ? err.message : 'Erro inesperado.')
    }
  }

  return (
    <>
      <Button size="sm" variant="ghost" className="text-red-700" onClick={() => setOpen(true)}>Excluir</Button>
      <Dialog open={open} onClose={() => setOpen(false)} title={`Excluir ${name}?`}
        footer={<><Button variant="secondary" onClick={() => setOpen(false)}>Cancelar</Button><Button variant="danger" loading={remove.isPending} onClick={confirm}>Excluir</Button></>}>
        <div className="space-y-3">
          {error && <Alert tone="error">{error}</Alert>}
          <p className="text-sm text-slate-600">{warning} A exclusão fica registrada na auditoria.</p>
        </div>
      </Dialog>
    </>
  )
}
