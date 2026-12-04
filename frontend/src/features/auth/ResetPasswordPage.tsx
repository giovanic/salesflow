import { useForm } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { useMutation } from '@tanstack/react-query'
import { Link, useSearchParams } from 'react-router'
import { AuthLayout } from '@/components/layout/AuthLayout'
import { Alert, Button, InputField } from '@/components/ui'
import { api, ApiError } from '@/lib/api'
import { resetPasswordSchema, type ResetPasswordValues } from './schemas'

export function ResetPasswordPage() {
  const [params] = useSearchParams()
  const token = params.get('token') ?? ''
  const reset = useMutation({
    mutationFn: ({ password }: ResetPasswordValues) => api.put(`/auth/passwords/${encodeURIComponent(token)}`, { password }),
  })
  const { register, handleSubmit, formState: { errors } } = useForm<ResetPasswordValues>({
    resolver: zodResolver(resetPasswordSchema),
  })

  return (
    <AuthLayout title="Nova senha" footer={<Link to="/entrar" className="font-medium text-brand-600 hover:underline">Ir para o login</Link>}>
      {!token ? (
        <Alert tone="error">Link inválido. Solicite uma nova redefinição de senha.</Alert>
      ) : reset.isSuccess ? (
        <Alert tone="success" title="Senha alterada">
          Por segurança, todas as sessões foram encerradas. Entre novamente com a nova senha.
        </Alert>
      ) : (
        <form onSubmit={handleSubmit((values) => reset.mutate(values))} className="space-y-4" noValidate>
          {reset.error && (
            <Alert tone="error">{reset.error instanceof ApiError ? reset.error.message : 'Erro inesperado.'}</Alert>
          )}
          <InputField label="Nova senha" type="password" autoComplete="new-password" autoFocus error={errors.password?.message} {...register('password')} />
          <InputField label="Confirme a senha" type="password" autoComplete="new-password" error={errors.confirmation?.message} {...register('confirmation')} />
          <Button type="submit" className="w-full" loading={reset.isPending}>Salvar nova senha</Button>
        </form>
      )}
    </AuthLayout>
  )
}
