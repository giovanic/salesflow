import { QueryClient } from '@tanstack/react-query'
import { ApiError, setUnauthorizedListener } from '@/lib/api'
import { meQueryKey } from '@/features/auth/session'

export const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      staleTime: 30_000,
      refetchOnWindowFocus: true,
      // Erros de autorização/validação não melhoram tentando de novo.
      retry: (failureCount, error) =>
        !(error instanceof ApiError && error.status >= 400 && error.status < 500) && failureCount < 2,
    },
  },
})

// Sessão expirada ou revogada no servidor: zera o estado e os guardas levam ao login.
setUnauthorizedListener(() => {
  queryClient.removeQueries({ predicate: (query) => query.queryKey[0] !== meQueryKey[0] })
  queryClient.setQueryData(meQueryKey, null)
})
