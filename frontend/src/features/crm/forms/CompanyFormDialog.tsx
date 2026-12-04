import { useState } from 'react'
import { useForm } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { z } from 'zod'
import { Alert, Button, Dialog, InputField, SelectField, TextareaField } from '@/components/ui'
import { applyServerErrors } from '@/lib/forms'
import { formatCnpj } from '@/lib/format'
import type { Company } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useSaveCompany } from '../api'
import { TagInput } from '../components/TagInput'
import { companySizeOptions, stateOptions } from '../labels'

const optional = z.string().trim().max(500)
const schema = z.object({
  name: z.string().trim().min(1, 'Informe o nome').max(160),
  legal_name: optional, document: z.string().trim().refine((value) => !value || value.replace(/\D/g, '').length === 14, 'CNPJ deve ter 14 dígitos'),
  domain: optional, website: optional, phone: optional, segment: optional, size: optional, city: optional, state: optional,
  linkedin_url: optional, source: optional, description: z.string().max(10_000),
})
type Values = z.infer<typeof schema>
const FIELDS = Object.keys(schema.shape) as Array<keyof Values>

export function CompanyFormDialog({ company, onClose, onSaved }: { company?: Company; onClose: () => void; onSaved?: (company: Company) => void }) {
  const save = useSaveCompany()
  const [tags, setTags] = useState(company?.tags.map((tag) => tag.name) ?? [])
  const [formError, setFormError] = useState<string | null>(null)
  const { register, handleSubmit, setError, formState: { errors } } = useForm<Values>({
    resolver: zodResolver(schema),
    defaultValues: Object.fromEntries(FIELDS.map((field) => [field, field === 'document' ? formatCnpj(company?.document) : (company?.[field] ?? '')])) as Values,
  })

  const onSubmit = handleSubmit(async (values) => {
    setFormError(null)
    const payload = Object.fromEntries(Object.entries(values).map(([key, value]) => [key, value === '' ? null : value]))
    try {
      const saved = await save.mutateAsync({ id: company?.id, ...payload, tags })
      toast.success(company ? 'Empresa atualizada' : 'Empresa criada')
      onSaved?.(saved)
      onClose()
    } catch (error) {
      setFormError(applyServerErrors(error, setError, FIELDS))
    }
  })

  return (
    <Dialog open onClose={onClose} title={company ? `Editar ${company.name}` : 'Nova empresa'}
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button type="submit" form="company-form" loading={save.isPending}>Salvar</Button></>}>
      <form id="company-form" onSubmit={onSubmit} noValidate className="max-h-[65vh] space-y-3 overflow-y-auto pr-1">
        {formError && <Alert tone="error">{formError}</Alert>}
        <InputField label="Nome" error={errors.name?.message} {...register('name')} />
        <div className="grid gap-3 sm:grid-cols-2">
          <InputField label="CNPJ" inputMode="numeric" error={errors.document?.message} {...register('document')} />
          <InputField label="Razão social" error={errors.legal_name?.message} {...register('legal_name')} />
          <InputField label="Site" placeholder="empresa.com.br" error={errors.website?.message} {...register('website')} />
          <InputField label="Domínio" hint="Preenchido a partir do site se ficar vazio" error={errors.domain?.message} {...register('domain')} />
          <InputField label="Telefone" error={errors.phone?.message} {...register('phone')} />
          <InputField label="Segmento" error={errors.segment?.message} {...register('segment')} />
          <SelectField label="Porte" placeholder="Não informado" options={companySizeOptions} error={errors.size?.message} {...register('size')} />
          <InputField label="LinkedIn" error={errors.linkedin_url?.message} {...register('linkedin_url')} />
          <InputField label="Cidade" error={errors.city?.message} {...register('city')} />
          <SelectField label="UF" placeholder="—" options={stateOptions} error={errors.state?.message} {...register('state')} />
        </div>
        <InputField label="Origem" placeholder="Ex.: Evento, indicação, LinkedIn" error={errors.source?.message} {...register('source')} />
        <TagInput value={tags} onChange={setTags} />
        <TextareaField label="Descrição" error={errors.description?.message} {...register('description')} />
      </form>
    </Dialog>
  )
}
