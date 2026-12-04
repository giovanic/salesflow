import { useForm } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { useMutation } from '@tanstack/react-query'
import { Link } from 'react-router'
import { AuthLayout } from '@/components/layout/AuthLayout'
import { Alert, Button, InputField } from '@/components/ui'
import { api, ApiError } from '@/lib/api'
import { forgotPasswordSchema, type ForgotPasswordValues } from './schemas'

export function ForgotPasswordPage() {
  const request = useMutation({ mutationFn: (values: ForgotPasswordValues) => api.post('/auth/passwords', values) })
  const { register, handleSubmit, formState: { errors } } = useForm<ForgotPasswordValues>({
    resolver: zodResolver(forgotPasswordSchema),
  })

  return (
    <AuthLayout
      title="Recuperar senha"
      subtitle="Enviaremos um link para você criar uma nova senha."
      footer={<Link to="/entrar" className="font-medium text-brand-600 hover:underline">Voltar para o login</Link>}
    >
      {request.isSuccess ? (
        <Alert tone="success" title="Verifique seu e-mail">
          Se houver uma conta com esse e-mail, você receberá um link válido por 15 minutos.
        </Alert>
      ) : (
        <form onSubmit={handleSubmit((values) => request.mutate(values))} className="space-y-4" noValidate>
          {request.error && <Alert tone="error">{request.error instanceof ApiError ? request.error.message : 'Erro inesperado.'}</Alert>}
          <InputField label="E-mail" type="email" autoComplete="email" autoFocus error={errors.email?.message} {...register('email')} />
          <Button type="submit" className="w-full" loading={request.isPending}>Enviar link</Button>
        </form>
      )}
    </AuthLayout>
  )
}
