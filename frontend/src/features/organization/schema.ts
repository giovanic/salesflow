import { z } from 'zod'

export const organizationSchema = z.object({
  name: z.string().trim().min(2, 'Informe o nome da empresa').max(120, 'Nome muito longo'),
  segment: z.string().optional(),
  company_size: z.string().optional(),
  document: z
    .string()
    .optional()
    .refine((value) => !value || value.replace(/\D/g, '').length === 14, 'CNPJ deve ter 14 dígitos'),
  timezone: z.string().optional(),
})

export type OrganizationValues = z.infer<typeof organizationSchema>
