import { useEffect, useState } from 'react'
import { useForm } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { Alert, Button, Card, CardHeader, InputField, SelectField } from '@/components/ui'
import { meQueryKey, useSession } from '@/features/auth/session'
import { api } from '@/lib/api'
import { applyServerErrors } from '@/lib/forms'
import type { Organization } from '@/lib/types'
import { toast } from '@/stores/toast'
import { companySizeOptions, segmentOptions, timezoneOptions } from './options'
import { LogoCard } from './LogoCard'
import { organizationSchema, type OrganizationValues } from './schema'

export function OrganizationSettingsPage() {
  const { organization, can } = useSession()
  const queryClient = useQueryClient()
  const canEdit = can('organization.manage')
  const [formError, setFormError] = useState<string | null>(null)
  const save = useMutation({
    mutationFn: (values: OrganizationValues) => api.patch<Organization>('/organization', values),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: meQueryKey }),
  })
  const { register, handleSubmit, reset, setError, formState: { errors, isDirty } } = useForm<OrganizationValues>({
    resolver: zodResolver(organizationSchema),
  })

  useEffect(() => {
    if (organization) {
      reset({
        name: organization.name,
        segment: organization.segment ?? '',
        company_size: organization.company_size ?? '',
        document: organization.document ?? '',
        timezone: organization.timezone,
      })
    }
  }, [organization, reset])

  if (!organization) return null

  const onSubmit = handleSubmit(async (values) => {
    setFormError(null)
    try {
      await save.mutateAsync(values)
      toast.success('Dados da organização salvos')
    } catch (error) {
      setFormError(applyServerErrors(error, setError, ['name', 'segment', 'company_size', 'document', 'timezone']))
    }
  })

  return (
    <div className="space-y-6">
      <Card>
        <CardHeader title="Dados da organização" description={`Identificador: ${organization.slug}`} />
        <form onSubmit={onSubmit} className="space-y-4 p-5" noValidate>
          {!canEdit && <Alert>Somente quem tem permissão de administrar a organização pode alterar estes dados.</Alert>}
          {formError && <Alert tone="error">{formError}</Alert>}
          <fieldset disabled={!canEdit} className="grid gap-4 sm:grid-cols-2">
            <div className="sm:col-span-2"><InputField label="Nome" error={errors.name?.message} {...register('name')} /></div>
            <SelectField label="Segmento" placeholder="Não informado" options={segmentOptions} {...register('segment')} />
            <SelectField label="Tamanho" placeholder="Não informado" options={companySizeOptions} {...register('company_size')} />
            <InputField label="CNPJ" inputMode="numeric" error={errors.document?.message} {...register('document')} />
            <SelectField label="Fuso horário" options={timezoneOptions} {...register('timezone')} />
          </fieldset>
          {canEdit && (
            <div className="flex justify-end">
              <Button type="submit" disabled={!isDirty} loading={save.isPending}>Salvar alterações</Button>
            </div>
          )}
        </form>
      </Card>
      <LogoCard organization={organization} canEdit={canEdit} />
    </div>
  )
}
