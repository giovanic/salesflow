import { useForm } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { z } from 'zod'
import { Alert, Button, InputField, SelectField } from '@/components/ui'
import { emailSchema } from '@/features/auth/schemas'
import { applyServerErrors } from '@/lib/forms'
import { toast } from '@/stores/toast'
import { useState } from 'react'
import { useInvite, useRoles } from './api'

const inviteSchema = z.object({ email: emailSchema, role_id: z.string().min(1, 'Escolha a função') })
type InviteValues = z.infer<typeof inviteSchema>

export function InviteForm({ onInvited }: { onInvited?: () => void }) {
  const roles = useRoles()
  const invite = useInvite()
  const [formError, setFormError] = useState<string | null>(null)
  const { register, handleSubmit, reset, setError, formState: { errors } } = useForm<InviteValues>({
    resolver: zodResolver(inviteSchema),
    defaultValues: { email: '', role_id: '' },
  })
  const roleOptions = (roles.data ?? []).map((role) => ({ value: role.id, label: role.name }))

  const onSubmit = handleSubmit(async (values) => {
    setFormError(null)
    try {
      await invite.mutateAsync(values)
      toast.success(`Convite enviado para ${values.email}`)
      reset({ email: '', role_id: values.role_id })
      onInvited?.()
    } catch (error) {
      setFormError(applyServerErrors(error, setError, ['email', 'role_id']))
    }
  })

  return (
    <form onSubmit={onSubmit} className="space-y-3" noValidate>
      {formError && <Alert tone="error">{formError}</Alert>}
      <div className="grid gap-3 sm:grid-cols-[1fr_12rem]">
        <InputField label="E-mail" type="email" placeholder="nome@empresa.com.br" error={errors.email?.message} {...register('email')} />
        <SelectField label="Função" placeholder={roles.isPending ? 'Carregando…' : 'Selecione'} options={roleOptions} error={errors.role_id?.message} {...register('role_id')} />
      </div>
      <div className="flex justify-end">
        <Button type="submit" loading={invite.isPending}>Enviar convite</Button>
      </div>
    </form>
  )
}
