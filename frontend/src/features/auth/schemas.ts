import { z } from 'zod'

export const emailSchema = z.string().trim().min(1, 'Informe o e-mail').pipe(z.email('E-mail inválido'))
export const passwordSchema = z
  .string()
  .min(10, 'A senha precisa ter pelo menos 10 caracteres')
  .max(72, 'A senha pode ter no máximo 72 caracteres')

export const signInSchema = z.object({
  email: emailSchema,
  password: z.string().min(1, 'Informe a senha'),
})

export const signUpSchema = z.object({
  name: z.string().trim().min(2, 'Informe seu nome'),
  email: emailSchema,
  password: passwordSchema,
})

export const forgotPasswordSchema = z.object({ email: emailSchema })

export const resetPasswordSchema = z
  .object({ password: passwordSchema, confirmation: z.string() })
  .refine((values) => values.password === values.confirmation, {
    message: 'As senhas não conferem',
    path: ['confirmation'],
  })

export type SignInValues = z.infer<typeof signInSchema>
export type SignUpValues = z.infer<typeof signUpSchema>
export type ForgotPasswordValues = z.infer<typeof forgotPasswordSchema>
export type ResetPasswordValues = z.infer<typeof resetPasswordSchema>
