import { useState } from 'react'
import { useForm } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { Link, useNavigate, useSearchParams } from 'react-router'
import { AuthLayout } from '@/components/layout/AuthLayout'
import { Alert, Button, InputField, SelectField } from '@/components/ui'
import { applyServerErrors } from '@/lib/forms'
import { useCreateOrganization, useSession } from '@/features/auth/session'
import { companySizeOptions, segmentOptions, timezoneOptions } from '@/features/organization/options'
import { organizationSchema, type OrganizationValues } from '@/features/organization/schema'

/** Passo 1 do onboarding: cria a organização (quem cria vira proprietário). */
export function OnboardingPage() {
  const { me } = useSession()
  const [params] = useSearchParams()
  const navigate = useNavigate()
  const createOrganization = useCreateOrganization()
  const [formError, setFormError] = useState<string | null>(null)
  const { register, handleSubmit, setError, formState: { errors } } = useForm<OrganizationValues>({
    resolver: zodResolver(organizationSchema),
    defaultValues: { timezone: 'America/Sao_Paulo' },
  })
  const isAdditional = params.get('nova') === '1' || (me?.organizations.length ?? 0) > 0

  const onSubmit = handleSubmit(async (values) => {
    setFormError(null)
    try {
      await createOrganization.mutateAsync(values)
      navigate('/onboarding/equipe', { replace: true })
    } catch (error) {
      setFormError(applyServerErrors(error, setError, ['name', 'segment', 'company_size', 'document', 'timezone']))
    }
  })

  return (
    <AuthLayout
      title={isAdditional ? 'Nova organização' : `Bem-vindo(a), ${me?.user.name.split(' ')[0] ?? ''}!`}
      subtitle="Conte um pouco sobre a empresa. Você poderá alterar esses dados depois."
      footer={isAdditional ? <Link to="/" className="font-medium text-brand-600 hover:underline">Cancelar</Link> : undefined}
    >
      <div className="mb-6 flex items-center gap-2 text-xs font-medium text-slate-500" aria-label="Etapa 1 de 2">
        <span className="h-1.5 flex-1 rounded-full bg-brand-600" />
        <span className="h-1.5 flex-1 rounded-full bg-slate-200" />
      </div>
      <form onSubmit={onSubmit} className="space-y-4" noValidate>
        {formError && <Alert tone="error">{formError}</Alert>}
        <InputField label="Nome da empresa" autoFocus error={errors.name?.message} {...register('name')} />
        <div className="grid gap-4 sm:grid-cols-2">
          <SelectField label="Segmento" placeholder="Selecione" options={segmentOptions} error={errors.segment?.message} {...register('segment')} />
          <SelectField label="Tamanho" placeholder="Selecione" options={companySizeOptions} error={errors.company_size?.message} {...register('company_size')} />
        </div>
        <InputField label="CNPJ (opcional)" inputMode="numeric" placeholder="00.000.000/0000-00" error={errors.document?.message} {...register('document')} />
        <SelectField label="Fuso horário" options={timezoneOptions} hint="Usado em cadências e horários permitidos de contato." error={errors.timezone?.message} {...register('timezone')} />
        <Button type="submit" className="w-full" loading={createOrganization.isPending}>Continuar</Button>
      </form>
    </AuthLayout>
  )
}
