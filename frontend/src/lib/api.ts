/**
 * Cliente da API /api/v1. A sessão vai no cookie httpOnly (mesma origem via proxy),
 * então nenhum token é guardado no navegador. Erros seguem o envelope
 * { error: { code, message, details } } e viram ApiError.
 */
export type ApiErrorDetails = Record<string, string[] | string | undefined> & {
  missing_permissions?: string[]
}

export class ApiError extends Error {
  readonly status: number
  readonly code: string
  readonly details?: ApiErrorDetails

  constructor(status: number, code: string, message: string, details?: ApiErrorDetails) {
    super(message)
    this.name = 'ApiError'
    this.status = status
    this.code = code
    this.details = details
  }

  /** Mensagens de validação por campo, prontas para o React Hook Form. */
  fieldErrors(): Record<string, string> {
    if (this.code !== 'validation_failed' || !this.details) return {}
    return Object.fromEntries(
      Object.entries(this.details)
        .filter(([, value]) => Array.isArray(value) && value.length > 0)
        .map(([field, value]) => [field, (value as string[])[0]]),
    )
  }
}

export type Pagination = { page: number; per_page: number; total: number; total_pages: number }
export type Paginated<T> = { data: T[]; meta: { pagination: Pagination } }

type Method = 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE'

type UnauthorizedListener = () => void
let onUnauthorized: UnauthorizedListener | null = null
export function setUnauthorizedListener(listener: UnauthorizedListener | null) {
  onUnauthorized = listener
}

async function request<T>(method: Method, path: string, body?: unknown, headers: Record<string, string> = {}): Promise<T> {
  let response: Response
  const multipart = body instanceof FormData
  try {
    response = await fetch(`/api/v1${path}`, {
      method,
      credentials: 'same-origin',
      headers: {
        Accept: 'application/json',
        ...(body === undefined || multipart ? {} : { 'Content-Type': 'application/json' }),
        ...headers,
      },
      body: body === undefined ? undefined : multipart ? body : JSON.stringify(body),
    })
  } catch {
    throw new ApiError(0, 'network_error', 'Sem conexão com o servidor. Verifique sua internet.')
  }

  if (response.status === 204) return undefined as T

  const payload = await response.json().catch(() => null)
  // 202 pode vir sem corpo (pedido de redefinição de senha) ou com o recurso enfileirado.
  if (response.status === 202 && payload === null) return undefined as T
  if (!response.ok) {
    const error = payload?.error
    if (response.status === 401) onUnauthorized?.()
    throw new ApiError(
      response.status,
      error?.code ?? 'http_error',
      error?.message ?? 'Erro inesperado. Tente novamente.',
      error?.details,
    )
  }
  return payload as T
}

/** Atalhos que devolvem só `data` (ou o envelope completo, em listas paginadas). */
export const api = {
  get: <T>(path: string) => request<{ data: T }>('GET', path).then((r) => r.data),
  list: <T>(path: string) => request<Paginated<T>>('GET', path),
  post: <T>(path: string, body?: unknown) =>
    request<{ data: T } | undefined>('POST', path, body ?? {}).then((r) => r?.data as T),
  put: <T>(path: string, body?: unknown) =>
    request<{ data: T } | undefined>('PUT', path, body ?? {}).then((r) => r?.data as T),
  patch: <T>(path: string, body?: unknown) =>
    request<{ data: T } | undefined>('PATCH', path, body ?? {}).then((r) => r?.data as T),
  delete: (path: string) => request<void>('DELETE', path),
  /** Envio de arquivo (multipart). O navegador define o Content-Type com o boundary. */
  upload: <T>(path: string, form: FormData, headers?: Record<string, string>) =>
    request<{ data: T }>('POST', path, form, headers).then((r) => r.data),
}

export function toQuery(params: Record<string, string | number | undefined>): string {
  const search = new URLSearchParams()
  for (const [key, value] of Object.entries(params)) {
    if (value !== undefined && value !== '') search.set(key, String(value))
  }
  const query = search.toString()
  return query ? `?${query}` : ''
}
