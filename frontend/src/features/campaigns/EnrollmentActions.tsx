import { useState } from 'react'
import { Alert, Button, Dialog } from '@/components/ui'
import { ApiError } from '@/lib/api'
import type { CadenceEnrollment, EnrollmentStatus } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useChangeEnrollmentStatus } from './api'

const errorMessage = (error: unknown) => (error instanceof ApiError ? error.message : 'Erro inesperado. Tente novamente.')

/** Pausar, retomar e encerrar a cadência de um lead (na campanha e na ficha). Encerrar pede confirmação. */
export function EnrollmentActions({ enrollment }: { enrollment: CadenceEnrollment }) {
  const change = useChangeEnrollmentStatus()
  const [confirming, setConfirming] = useState(false)
  const [error, setError] = useState<string | null>(null)
  if (!enrollment.can_change || (enrollment.status !== 'active' && enrollment.status !== 'paused')) return null

  const run = async (status: EnrollmentStatus, success: string) => {
    setError(null)
    try {
      await change.mutateAsync({ id: enrollment.id, status })
      toast.success(success)
      setConfirming(false)
    } catch (err) {
      if (confirming) setError(errorMessage(err))
      else toast.error(errorMessage(err))
    }
  }

  return (
    <div className="flex gap-1">
      {enrollment.status === 'active'
        ? <Button size="sm" variant="ghost" loading={change.isPending} onClick={() => run('paused', 'Cadência pausada')}>Pausar</Button>
        : <Button size="sm" variant="ghost" loading={change.isPending} onClick={() => run('active', 'Cadência retomada')}>Retomar</Button>}
      <Button size="sm" variant="ghost" className="text-red-700" onClick={() => setConfirming(true)}>Encerrar</Button>
      {confirming && (
        <Dialog open onClose={() => setConfirming(false)} title={`Encerrar a cadência de ${enrollment.lead.name}?`}
          footer={<><Button variant="secondary" onClick={() => setConfirming(false)}>Cancelar</Button>
            <Button variant="danger" loading={change.isPending} onClick={() => run('stopped', 'Cadência encerrada')}>Encerrar cadência</Button></>}>
          <div className="space-y-3 text-sm text-slate-600">
            {error && <Alert tone="error">{error}</Alert>}
            <p>Os próximos passos não saem. Mensagens já na fila são canceladas. Fica registrado no histórico do lead.</p>
          </div>
        </Dialog>
      )}
    </div>
  )
}
