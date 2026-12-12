import { useState } from 'react'
import { Alert, Button, Dialog, InputField, SelectField, TextareaField } from '@/components/ui'
import { ApiError } from '@/lib/api'
import type { ChannelAccount, ChannelProvider } from '@/lib/types'
import { toast } from '@/stores/toast'
import { filledSecrets, providerLabels, useSaveChannelAccount } from './api'

const errorMessage = (error: unknown) => (error instanceof ApiError ? error.message : 'Erro inesperado. Tente novamente.')
const text = (value: unknown) => (value == null ? '' : String(value))

/** Caixa de e-mail: sandbox (testes) ou SMTP para enviar + IMAP para ler respostas e bounces. */
export function EmailAccountDialog({ account, onClose }: { account: ChannelAccount | null; onClose: () => void }) {
  const save = useSaveChannelAccount()
  const settings = account?.settings ?? {}
  const [provider, setProvider] = useState<ChannelProvider>(account?.provider ?? 'smtp_imap')
  const [form, setForm] = useState({
    name: account?.name ?? '', from_address: text(settings.from_address), from_name: text(settings.from_name),
    signature: text(settings.signature), daily_limit: String(account?.daily_limit ?? 200),
    smtp_host: text(settings.smtp_host), smtp_port: text(settings.smtp_port || '587'), smtp_username: text(settings.smtp_username),
    imap_host: text(settings.imap_host), imap_port: text(settings.imap_port || '993'), imap_username: text(settings.imap_username),
  })
  const [secrets, setSecrets] = useState({ smtp_password: '', imap_password: '' })
  const [isDefault, setIsDefault] = useState(account?.default ?? true)
  const [error, setError] = useState<string | null>(null)
  const real = provider === 'smtp_imap'
  const field = (key: keyof typeof form) => ({
    value: form[key], onChange: (event: { target: { value: string } }) => setForm({ ...form, [key]: event.target.value }),
  })
  const secretField = (key: keyof typeof secrets) => ({
    value: secrets[key], onChange: (event: { target: { value: string } }) => setSecrets({ ...secrets, [key]: event.target.value }),
  })
  const keepHint = account ? 'Deixe em branco para manter a senha atual.' : undefined

  const submit = async () => {
    setError(null)
    if (!form.name.trim()) return setError('Informe o nome da caixa.')
    if (!form.from_address.trim()) return setError('Informe o e-mail do remetente.')
    const smtp: Record<string, string | number | null> = real ? {
      smtp_host: form.smtp_host.trim(), smtp_port: Number(form.smtp_port) || null, smtp_username: form.smtp_username.trim(),
      imap_host: form.imap_host.trim(), imap_port: Number(form.imap_port) || null, imap_username: form.imap_username.trim(),
    } : {}
    try {
      await save.mutateAsync({
        id: account?.id, channel: account ? undefined : 'email', provider: account ? undefined : provider,
        name: form.name.trim(), default: isDefault, daily_limit: Number(form.daily_limit) || 200,
        settings: { from_address: form.from_address.trim(), from_name: form.from_name.trim(), signature: form.signature.trim(), ...smtp },
        ...(real ? filledSecrets(secrets) : {}),
      })
      toast.success(account ? 'Caixa atualizada' : 'Caixa conectada')
      onClose()
    } catch (err) {
      setError(errorMessage(err))
    }
  }

  return (
    <Dialog open onClose={onClose} title={account ? `Editar ${account.name}` : 'Nova caixa de e-mail'}
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button loading={save.isPending} onClick={submit}>Salvar</Button></>}>
      <div className="space-y-3">
        {error && <Alert tone="error">{error}</Alert>}
        <SelectField label="Provedor" value={provider} disabled={Boolean(account)}
          onChange={(event) => setProvider(event.target.value as ChannelProvider)}
          options={(['smtp_imap', 'sandbox'] as const).map((value) => ({ value, label: providerLabels[value] }))} />
        <InputField label="Nome" maxLength={120} {...field('name')} />
        <div className="grid gap-3 sm:grid-cols-2">
          <InputField label="E-mail do remetente" type="email" {...field('from_address')} />
          <InputField label="Nome do remetente" {...field('from_name')} />
        </div>
        <TextareaField label="Assinatura" rows={2} hint="Cargo, telefone ou site. Aparece no fim de todo e-mail, ao lado do logo, e na variável {{remetente.assinatura}}." {...field('signature')} />
        <InputField label="Limite de envios por dia" type="number" min={1} max={10000} {...field('daily_limit')} />

        {real && (
          <>
            <fieldset className="space-y-3 rounded-lg p-3 ring-1 ring-slate-200">
              <legend className="px-1 text-sm font-medium text-slate-700">Envio (SMTP)</legend>
              <div className="grid gap-3 sm:grid-cols-[1fr_6rem]">
                <InputField label="Servidor SMTP" {...field('smtp_host')} />
                <InputField label="Porta SMTP" type="number" {...field('smtp_port')} />
              </div>
              <InputField label="Usuário SMTP" autoComplete="off" {...field('smtp_username')} />
              <InputField label="Senha SMTP" type="password" autoComplete="new-password" hint={keepHint} {...secretField('smtp_password')} />
            </fieldset>
            <fieldset className="space-y-3 rounded-lg p-3 ring-1 ring-slate-200">
              <legend className="px-1 text-sm font-medium text-slate-700">Leitura de respostas (IMAP)</legend>
              <div className="grid gap-3 sm:grid-cols-[1fr_6rem]">
                <InputField label="Servidor IMAP" {...field('imap_host')} />
                <InputField label="Porta IMAP" type="number" {...field('imap_port')} />
              </div>
              <InputField label="Usuário IMAP" autoComplete="off" {...field('imap_username')} />
              <InputField label="Senha IMAP" type="password" autoComplete="new-password" hint={keepHint} {...secretField('imap_password')} />
            </fieldset>
          </>
        )}

        <label className="flex items-start gap-2 text-sm">
          <input type="checkbox" className="mt-0.5" checked={isDefault} onChange={(event) => setIsDefault(event.target.checked)} />
          <span><span className="font-medium text-slate-800">Caixa padrão</span><br />
            <span className="text-slate-500">Envia por quem não tem caixa própria conectada.</span></span>
        </label>
      </div>
    </Dialog>
  )
}
