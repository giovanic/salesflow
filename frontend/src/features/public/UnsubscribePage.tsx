import { useMutation, useQuery } from '@tanstack/react-query'
import { useParams } from 'react-router'
import { AuthLayout } from '@/components/layout/AuthLayout'
import { Alert, Button, PageLoader } from '@/components/ui'
import { api, ApiError } from '@/lib/api'

type UnsubscribeTarget = { organization_name: string; channel: 'email' | 'whatsapp'; masked_address: string | null; already: boolean }

/**
 * Página pública do link de descadastro do e-mail. Abrir a página não descadastra (leitores de e-mail
 * e antivírus visitam links sozinhos): só o clique no botão envia o POST.
 */
export function UnsubscribePage() {
  const { token = '' } = useParams()
  const target = useQuery({ queryKey: ['unsubscribe', token], queryFn: () => api.get<UnsubscribeTarget>(`/unsubscribe/${token}`), retry: false })
  const confirm = useMutation({ mutationFn: () => api.post(`/unsubscribe/${token}`) })

  if (target.isPending) return <PageLoader />
  if (target.isError) {
    return (
      <AuthLayout title="Descadastro">
        <Alert tone="error">Link inválido. Use o link do e-mail mais recente que você recebeu.</Alert>
      </AuthLayout>
    )
  }

  const t = target.data
  const done = confirm.isSuccess || t.already
  return (
    <AuthLayout title="Descadastro" subtitle={`Mensagens de ${t.organization_name}`}>
      {done ? (
        <Alert tone="success" title="Pronto">
          {t.masked_address ?? 'Este endereço'} não vai mais receber mensagens de {t.organization_name}.
        </Alert>
      ) : (
        <div className="space-y-4">
          {confirm.error && <Alert tone="error">{confirm.error instanceof ApiError ? confirm.error.message : 'Erro inesperado. Tente novamente.'}</Alert>}
          <p className="text-sm text-slate-600">
            Confirme para parar de receber {t.channel === 'email' ? 'e-mails' : 'mensagens'} de {t.organization_name} em{' '}
            <strong className="text-slate-900">{t.masked_address}</strong>.
          </p>
          <Button className="w-full" loading={confirm.isPending} onClick={() => confirm.mutate()}>Confirmar descadastro</Button>
        </div>
      )}
    </AuthLayout>
  )
}
