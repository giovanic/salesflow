import { useState } from 'react'
import { useForm } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { z } from 'zod'
import { Alert, Button, Dialog, InputField, SelectField, TextareaField } from '@/components/ui'
import { applyServerErrors } from '@/lib/forms'
import type { CompanyRef, Contact } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useSaveContact } from '../api'
import { RecordPicker, type PickedRecord } from '../components/RecordPicker'
import { TagInput } from '../components/TagInput'
import { legalBasisOptions } from '../labels'

const optional = z.string().trim().max(500)
const schema = z.object({
  name: z.string().trim().min(1, 'Informe o nome').max(160),
  email: z.string().trim().refine((value) => !value || z.email().safeParse(value).success, 'E-mail inválido'),
  phone: optional, job_title: optional, linkedin_url: optional, source: optional,
  legal_basis: z.string().min(1, 'Informe a base legal'),
  notes: z.string().max(10_000),
})
type Values = z.infer<typeof schema>
const FIELDS = Object.keys(schema.shape) as Array<keyof Values>

export function ContactFormDialog({ contact, company, onClose, onSaved }: {
  contact?: Contact
  company?: CompanyRef | null
  onClose: () => void
  onSaved?: (contact: Contact) => void
}) {
  const save = useSaveContact()
  const [picked, setPicked] = useState<PickedRecord | null>(contact?.company ?? company ?? null)
  const [tags, setTags] = useState(contact?.tags.map((tag) => tag.name) ?? [])
  const [formError, setFormError] = useState<string | null>(null)
  const { register, handleSubmit, setError, formState: { errors } } = useForm<Values>({
    resolver: zodResolver(schema),
    defaultValues: {
      name: contact?.name ?? '', email: contact?.email ?? '', phone: contact?.phone ?? '', job_title: contact?.job_title ?? '',
      linkedin_url: contact?.linkedin_url ?? '', source: contact?.source ?? '', notes: contact?.notes ?? '',
      legal_basis: contact?.legal_basis ?? 'legitimate_interest',
    },
  })

  const onSubmit = handleSubmit(async (values) => {
    setFormError(null)
    const payload = Object.fromEntries(Object.entries(values).map(([key, value]) => [key, value === '' ? null : value]))
    try {
      const saved = await save.mutateAsync({ id: contact?.id, ...payload, company_id: picked?.id ?? null, tags })
      toast.success(contact ? 'Contato atualizado' : 'Contato criado')
      onSaved?.(saved)
      onClose()
    } catch (error) {
      setFormError(applyServerErrors(error, setError, FIELDS))
    }
  })

  return (
    <Dialog open onClose={onClose} title={contact ? `Editar ${contact.name}` : 'Novo contato'}
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button type="submit" form="contact-form" loading={save.isPending}>Salvar</Button></>}>
      <form id="contact-form" onSubmit={onSubmit} noValidate className="max-h-[65vh] space-y-3 overflow-y-auto pr-1">
        {formError && <Alert tone="error">{formError}</Alert>}
        <InputField label="Nome" error={errors.name?.message} {...register('name')} />
        <div className="grid gap-3 sm:grid-cols-2">
          <InputField label="E-mail" type="email" error={errors.email?.message} {...register('email')} />
          <InputField label="Telefone" error={errors.phone?.message} {...register('phone')} />
          <InputField label="Cargo" error={errors.job_title?.message} {...register('job_title')} />
          <InputField label="LinkedIn" error={errors.linkedin_url?.message} {...register('linkedin_url')} />
        </div>
        <RecordPicker kind="companies" label="Empresa" value={picked} onChange={setPicked} />
        <div className="grid gap-3 sm:grid-cols-2">
          <SelectField label="Base legal (LGPD)" options={legalBasisOptions} error={errors.legal_basis?.message}
            hint="Por que a organização pode tratar os dados desta pessoa" {...register('legal_basis')} />
          <InputField label="Origem" error={errors.source?.message} {...register('source')} />
        </div>
        <TagInput value={tags} onChange={setTags} />
        <TextareaField label="Observações" error={errors.notes?.message} {...register('notes')} />
      </form>
    </Dialog>
  )
}
