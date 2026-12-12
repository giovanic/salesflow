import { useState } from 'react'
import { useForm, useWatch } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { z } from 'zod'
import { Alert, Button, Dialog, InputField, SelectField, TextareaField } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { isoToZonedInput, zonedInputToIso } from '@/features/meetings/time'
import { applyServerErrors } from '@/lib/forms'
import type { PrivacyRequest, PrivacyRequestChannel, PrivacyRequestKind } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useCreatePrivacyRequest } from './api'
import { options, requestChannels, requestKinds } from './labels'

const schema = z.object({
  kind: z.string().min(1, 'Informe o que a pessoa pediu'),
  subject_name: z.string().trim().min(1, 'Informe o nome do titular').max(160),
  subject_email: z.string().trim().refine((value) => !value || z.email().safeParse(value).success, 'E-mail inválido'),
  subject_phone: z.string().trim().max(40),
  received_at: z.string().min(1, 'Informe quando o pedido chegou'),
  received_via: z.string(),
  notes: z.string().max(10_000),
}).refine((values) => values.subject_email || values.subject_phone, {
  path: ['subject_email'], message: 'Informe o e-mail ou o telefone do titular',
})
type Values = z.infer<typeof schema>
const FIELDS = Object.keys(schema.shape) as Array<keyof Values>

/** Registro de um pedido de titular. `subject` vem preenchido quando aberto pela ficha do contato. */
export function RequestFormDialog({ subject, onClose, onSaved }: {
  subject?: { name: string; email: string | null; phone: string | null }
  onClose: () => void
  onSaved: (request: PrivacyRequest) => void
}) {
  const { organization } = useSession()
  const timeZone = organization?.timezone ?? 'America/Sao_Paulo'
  const create = useCreatePrivacyRequest()
  const [formError, setFormError] = useState<string | null>(null)
  const [now] = useState(() => new Date().toISOString())
  const { register, handleSubmit, setError, control, formState: { errors } } = useForm<Values>({
    resolver: zodResolver(schema),
    defaultValues: {
      kind: 'access', subject_name: subject?.name ?? '', subject_email: subject?.email ?? '', subject_phone: subject?.phone ?? '',
      received_at: isoToZonedInput(now, timeZone), received_via: 'email', notes: '',
    },
  })
  const kind = useWatch({ control, name: 'kind' }) as PrivacyRequestKind

  const onSubmit = handleSubmit(async (values) => {
    setFormError(null)
    try {
      const request = await create.mutateAsync({
        kind: values.kind as PrivacyRequestKind, received_via: values.received_via as PrivacyRequestChannel,
        subject_name: values.subject_name, subject_email: values.subject_email || null, subject_phone: values.subject_phone || null,
        received_at: zonedInputToIso(values.received_at, timeZone), notes: values.notes.trim() || null,
      })
      toast.success('Solicitação registrada')
      onSaved(request)
    } catch (error) {
      setFormError(applyServerErrors(error, setError, FIELDS))
    }
  })

  return (
    <Dialog open onClose={onClose} title="Nova solicitação de titular"
      description="O prazo de 15 dias conta da data em que o pedido chegou."
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button type="submit" form="privacy-request-form" loading={create.isPending}>Registrar</Button></>}>
      <form id="privacy-request-form" onSubmit={onSubmit} noValidate className="max-h-[65vh] space-y-3 overflow-y-auto pr-1">
        {formError && <Alert tone="error">{formError}</Alert>}
        <SelectField label="O que a pessoa pediu" options={options(requestKinds)} error={errors.kind?.message} {...register('kind')} />
        <p className="text-xs text-slate-500">{requestKinds[kind].hint}</p>
        <InputField label="Nome do titular" error={errors.subject_name?.message} {...register('subject_name')} />
        <div className="grid gap-3 sm:grid-cols-2">
          <InputField label="E-mail" type="email" error={errors.subject_email?.message} {...register('subject_email')} />
          <InputField label="Telefone" error={errors.subject_phone?.message} {...register('subject_phone')} />
          <InputField label="Recebida em" type="datetime-local" error={errors.received_at?.message} {...register('received_at')} />
          <SelectField label="Chegou por" options={options(requestChannels)} {...register('received_via')} />
        </div>
        <TextareaField label="Anotações internas" error={errors.notes?.message} {...register('notes')} />
      </form>
    </Dialog>
  )
}
