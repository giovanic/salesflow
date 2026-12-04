import type { FieldValues, Path, UseFormSetError } from 'react-hook-form'
import { ApiError } from './api'

/**
 * Leva erros de validação do backend para os campos do formulário.
 * Devolve a mensagem geral quando o erro não é de um campo conhecido.
 */
export function applyServerErrors<T extends FieldValues>(
  error: unknown,
  setError: UseFormSetError<T>,
  fields: Array<Path<T>>,
): string | null {
  if (!(error instanceof ApiError)) return 'Erro inesperado. Tente novamente.'
  const fieldErrors = error.fieldErrors()
  let unmatched = false
  for (const [field, message] of Object.entries(fieldErrors)) {
    if ((fields as string[]).includes(field)) setError(field as Path<T>, { type: 'server', message })
    else unmatched = true
  }
  return Object.keys(fieldErrors).length === 0 || unmatched ? error.message : null
}
