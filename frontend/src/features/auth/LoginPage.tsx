import { useState } from 'react'
import { useForm } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { Link, useNavigate, useSearchParams } from 'react-router'
import { AuthLayout } from '@/components/layout/AuthLayout'
import { Alert, Button, InputField } from '@/components/ui'
import { ApiError } from '@/lib/api'
import { safeNext } from '@/lib/redirect'
import { signInSchema, type SignInValues } from './schemas'
import { useSignIn } from './session'

export function LoginPage() {
  const [params] = useSearchParams()
  const navigate = useNavigate()
  const signIn = useSignIn()
  const [formError, setFormError] = useState<string | null>(null)
  const { register, handleSubmit, formState: { errors } } = useForm<SignInValues>({ resolver: zodResolver(signInSchema) })

  const onSubmit = handleSubmit(async (values) => {
    setFormError(null)
    try {
      await signIn.mutateAsync(values)
      navigate(safeNext(params.get('next')), { replace: true })
    } catch (error) {
      setFormError(error instanceof ApiError ? error.message : 'Não foi possível entrar.')
    }
  })

  return (
    <AuthLayout
      title="Entrar"
      subtitle="Acesse a operação de pré-vendas da sua empresa."
      footer={<>Ainda não tem conta? <Link to="/cadastro" className="font-medium text-brand-600 hover:underline">Criar conta</Link></>}
    >
      <form onSubmit={onSubmit} className="space-y-4" noValidate>
        {formError && <Alert tone="error">{formError}</Alert>}
        <InputField label="E-mail" type="email" autoComplete="email" autoFocus error={errors.email?.message} {...register('email')} />
        <InputField label="Senha" type="password" autoComplete="current-password" error={errors.password?.message} {...register('password')} />
        <div className="flex justify-end">
          <Link to="/esqueci-senha" className="text-sm font-medium text-brand-600 hover:underline">Esqueci minha senha</Link>
        </div>
        <Button type="submit" className="w-full" loading={signIn.isPending}>Entrar</Button>
      </form>
    </AuthLayout>
  )
}
