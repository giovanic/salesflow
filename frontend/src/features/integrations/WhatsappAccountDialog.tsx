import { useState } from 'react'
import { Alert, Button, Dialog, InputField, SelectField } from '@/components/ui'
import { ApiError } from '@/lib/api'
import type { ChannelAccount, ChannelProvider } from '@/lib/types'
import { toast } from '@/stores/toast'
import { filledSecrets, providerLabels, useSaveChannelAccount } from './api'

const errorMessage = (error: unknown) => (error instanceof ApiError ? error.message : 'Erro inesperado. Tente novamente.')
const text = (value: unknown) => (value == null ? '' : String(value))

/**
 * Número de WhatsApp pela API oficial (Cloud API da Meta) ou sandbox. Depois de salvar uma conta da Meta, o
 * diálogo mostra a URL do webhook e o token de verificação, que vão no painel do app na Meta.
 */
export function WhatsappAccountDialog({ account, onClose }: { account: ChannelAccount | null; onClose: () => void }) {
  const save = useSaveChannelAccount()
  const settings = account?.settings ?? {}
  const [provider, setProvider] = useState<ChannelProvider>(account?.provider ?? 'sandbox')
  const [form, setForm] = useState({
    name: account?.name ?? '', display_phone: text(settings.display_phone), phone_number_id: text(settings.phone_number_id),
    waba_id: text(settings.waba_id),
  })
  const [secrets, setSecrets] = useState({ access_token: '', app_secret: '' })
  const [isDefault, setIsDefault] = useState(account?.default ?? true)
  const [error, setError] = useState<string | null>(null)
  const [saved, setSaved] = useState<ChannelAccount | null>(null)
  const cloud = provider === 'whatsapp_cloud'
  const field = (key: keyof typeof form) => ({
    value: form[key], onChange: (event: { target: { value: string } }) => setForm({ ...form, [key]: event.target.value }),
  })
  const secretField = (key: keyof typeof secrets) => ({
    value: secrets[key], onChange: (event: { target: { value: string } }) => setSecrets({ ...secrets, [key]: event.target.value }),
  })
  const keepHint = account ? 'Deixe em branco para manter o atual.' : undefined

  const submit = async () => {
    setError(null)
    if (!form.name.trim()) return setError('Informe o nome da conta.')
    try {
      const result = await save.mutateAsync({
        id: account?.id, channel: account ? undefined : 'whatsapp', provider: account ? undefined : provider,
        name: form.name.trim(), default: isDefault,
        settings: {
          display_phone: form.display_phone.trim(),
          ...(cloud ? { phone_number_id: form.phone_number_id.trim(), waba_id: form.waba_id.trim() } : {}),
        },
        ...(cloud ? filledSecrets(secrets) : {}),
      })
      toast.success(account ? 'Conta atualizada' : 'WhatsApp conectado')
      if (result.provider === 'whatsapp_cloud') setSaved(result)
      else onClose()
    } catch (err) {
      setError(errorMessage(err))
    }
  }

  if (saved) {
    return (
      <Dialog open onClose={onClose} title="Configure o webhook na Meta" footer={<Button onClick={onClose}>Concluir</Button>}
        description="No painel do app na Meta (WhatsApp → Configuração), cole estes dois valores e assine o campo messages.">
        <div className="space-y-3">
          <InputField label="URL de retorno (webhook)" readOnly value={saved.webhook_url ?? ''} onFocus={(event) => event.target.select()} />
          <InputField label="Token de verificação" readOnly value={saved.verify_token ?? ''} onFocus={(event) => event.target.select()} />
        </div>
      </Dialog>
    )
  }

  return (
    <Dialog open onClose={onClose} title={account ? `Editar ${account.name}` : 'Conectar WhatsApp'}
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button loading={save.isPending} onClick={submit}>Salvar</Button></>}>
      <div className="space-y-3">
        {error && <Alert tone="error">{error}</Alert>}
        <SelectField label="Provedor" value={provider} disabled={Boolean(account)}
          onChange={(event) => setProvider(event.target.value as ChannelProvider)}
          options={(['sandbox', 'whatsapp_cloud'] as const).map((value) => ({ value, label: providerLabels[value] }))} />
        <InputField label="Nome" maxLength={120} {...field('name')} />
        <InputField label="Número exibido" placeholder="+55 11 4000-0000" {...field('display_phone')} />
        {cloud && (
          <>
            <div className="grid gap-3 sm:grid-cols-2">
              <InputField label="Phone number ID" {...field('phone_number_id')} />
              <InputField label="WhatsApp Business Account ID" {...field('waba_id')} />
            </div>
            <InputField label="Token de acesso" type="password" autoComplete="new-password" hint={keepHint} {...secretField('access_token')} />
            <InputField label="App secret" type="password" autoComplete="new-password" hint={keepHint ?? 'Valida a assinatura dos webhooks.'}
              {...secretField('app_secret')} />
          </>
        )}
        <label className="flex items-start gap-2 text-sm">
          <input type="checkbox" className="mt-0.5" checked={isDefault} onChange={(event) => setIsDefault(event.target.checked)} />
          <span><span className="font-medium text-slate-800">Número padrão</span><br />
            <span className="text-slate-500">Usado pelas cadências e respostas quando ninguém tem número próprio.</span></span>
        </label>
      </div>
    </Dialog>
  )
}
