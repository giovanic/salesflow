import { useState, type ChangeEvent } from 'react'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { Alert, Button, Card, CardHeader } from '@/components/ui'
import { meQueryKey } from '@/features/auth/session'
import { api, ApiError } from '@/lib/api'
import type { Organization } from '@/lib/types'
import { toast } from '@/stores/toast'
import { toLogoPng } from './logo'

const invalidImage = 'Não foi possível ler a imagem. Use um arquivo PNG, JPG ou WebP.'

export function LogoCard({ organization, canEdit }: { organization: Organization; canEdit: boolean }) {
  const queryClient = useQueryClient()
  const [error, setError] = useState<string | null>(null)
  const onError = (reason: Error) => setError(reason instanceof ApiError ? reason.message : invalidImage)
  const refresh = () => queryClient.invalidateQueries({ queryKey: meQueryKey })
  const upload = useMutation({
    mutationFn: async (file: File) => {
      const form = new FormData()
      form.set('file', await toLogoPng(file), 'logo.png')
      return api.upload<Organization>('/organization/logo', form)
    },
    onSuccess: async () => {
      await refresh()
      toast.success('Logo salvo')
    },
    onError,
  })
  const remove = useMutation({
    mutationFn: () => api.delete('/organization/logo'),
    onSuccess: async () => {
      await refresh()
      toast.success('Logo removido')
    },
    onError,
  })

  const onChange = (event: ChangeEvent<HTMLInputElement>) => {
    const file = event.target.files?.[0]
    event.target.value = '' // permite escolher o mesmo arquivo de novo
    setError(null)
    if (file) upload.mutate(file)
  }

  return (
    <Card>
      <CardHeader title="Logo da empresa" description="Aparece na assinatura dos e-mails enviados aos seus contatos." />
      <div className="space-y-4 p-5">
        {error && <Alert tone="error">{error}</Alert>}
        {organization.logo_version ? (
          <div className="flex flex-wrap items-center gap-4">
            <div className="rounded-lg border border-slate-200 bg-white p-4">
              <img src={`/api/v1/organization/logo?v=${organization.logo_version}`} alt={`Logo de ${organization.name}`} className="max-h-11 max-w-40" />
            </div>
            {canEdit && <Button variant="secondary" size="sm" loading={remove.isPending} onClick={() => { setError(null); remove.mutate() }}>Remover logo</Button>}
          </div>
        ) : (
          <p className="text-sm text-slate-500">Sem logo, a assinatura mostra a inicial da empresa.</p>
        )}
        {canEdit && (
          <div className="space-y-1.5">
            <label htmlFor="organization-logo" className="block text-sm font-medium text-slate-700">{organization.logo_version ? 'Trocar logo' : 'Enviar logo'}</label>
            <input id="organization-logo" type="file" accept="image/png,image/jpeg,image/webp" disabled={upload.isPending} onChange={onChange}
              className="block w-full text-sm text-slate-700 file:mr-3 file:rounded-lg file:border-0 file:bg-slate-100 file:px-3 file:py-2 file:text-sm file:font-medium hover:file:bg-slate-200" />
            <p className="text-xs text-slate-500">PNG, JPG ou WebP. O fundo do e-mail é branco: prefira a versão do logo para fundo claro.</p>
          </div>
        )}
      </div>
    </Card>
  )
}
