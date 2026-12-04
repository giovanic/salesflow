import { useState } from 'react'
import { Alert, Button, Dialog, InputField } from '@/components/ui'

/** Descartar um lead (etapa do tipo "lost") exige o motivo. */
export function LostReasonDialog({ stageName, onConfirm, onClose, loading, error }: {
  stageName: string
  onConfirm: (reason: string) => void
  onClose: () => void
  loading?: boolean
  error?: string | null
}) {
  const [reason, setReason] = useState('')
  return (
    <Dialog open onClose={onClose} title={`Mover para ${stageName}`} description="Informe o motivo do descarte. Ele aparece no histórico e nos relatórios."
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button loading={loading} disabled={!reason.trim()} onClick={() => onConfirm(reason.trim())}>Confirmar</Button></>}>
      <div className="space-y-3">
        {error && <Alert tone="error">{error}</Alert>}
        <InputField label="Motivo" value={reason} onChange={(event) => setReason(event.target.value)} placeholder="Ex.: Sem orçamento, sem fit, já é cliente" autoFocus />
      </div>
    </Dialog>
  )
}
