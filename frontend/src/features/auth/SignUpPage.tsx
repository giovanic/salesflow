import { useState } from 'react'
import { useForm } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { Link, useNavigate, useSearchParams } from 'react-router'
import { AuthLayout } from '@/components/layout/AuthLayout'
import { Alert, Button, InputField } from '@/components/ui'
import { applyServerErrors } from '@/lib/forms'
import { safeNext } from '@/lib/redirect'
import { signUpSchema, type SignUpValues } from './schemas'
import { useSignUp } from './session'

export function SignUpPage() {
  const [params] = useSearchParams()
  const navigate = useNavigate()
  const signUp = useSignUp()
  const [formError, setFormError] = useState<string | null>(null)
  const invitedEmail = params.get('email') ?? ''
  const { register, handleSubmit, setError, formState: { errors } } = useForm<SignUpValues>({
    resolver: zodResolver(signUpSchema),
    defaultValues: { email: invitedEmail },
  })

  const onSubmit = handleSubmit(async (values) => {
    setFormError(null)
    try {
      await signUp.mutateAsync(values)
      navigate(safeNext(params.get('next'), '/onboarding'), { replace: true })
    } catch (error) {
      setFormError(applyServerErrors(error, setError, ['name', 'email', 'password']))
    }
  })

  return (
    <AuthLayout
      title="Criar conta"
      subtitle="Comece a organizar sua operação SDR em minutos."
      footer={<>Já tem conta? <Link to={`/entrar${params.toString() ? `?${params}` : ''}`} className="font-medium text-brand-600 hover:underline">Entrar</Link></>}
    >
      <form onSubmit={onSubmit} className="space-y-4" noValidate>
        {formError && <Alert tone="error">{formError}</Alert>}
        <InputField label="Nome completo" autoComplete="name" autoFocus error={errors.name?.message} {...register('name')} />
        <InputField
          label="E-mail de trabalho"
          type="email"
          autoComplete="email"
          readOnly={Boolean(invitedEmail)}
          hint={invitedEmail ? 'E-mail definido pelo convite.' : undefined}
          error={errors.email?.message}
          {...register('email')}
        />
        <InputField label="Senha" type="password" autoComplete="new-password" hint="Mínimo de 10 caracteres." error={errors.password?.message} {...register('password')} />
        <Button type="submit" className="w-full" loading={signUp.isPending}>Criar conta</Button>
        <p className="text-xs text-slate-500">
          Ao criar a conta você concorda com os Termos de Uso e a Política de Privacidade do SalesFlow.
        </p>
      </form>
    </AuthLayout>
  )
}
