import type { ReactElement } from 'react'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { render } from '@testing-library/react'
import { createMemoryRouter, RouterProvider, type RouteObject } from 'react-router'
import { meQueryKey } from '@/features/auth/session'
import type { Me } from '@/lib/types'

export function buildMe(overrides: Partial<Me> = {}, permissions: string[] = []): Me {
  return {
    user: { id: 'u1', name: 'Ana Souza', email: 'ana@exemplo.com.br', locale: 'pt-BR', platform_admin: false },
    organizations: [{ id: 'o1', name: 'Acme', slug: 'acme', role: { key: 'sdr', name: 'SDR / BDR' } }],
    current_organization: {
      id: 'o1', name: 'Acme', slug: 'acme', status: 'active', document: null, segment: null, company_size: null,
      timezone: 'America/Sao_Paulo', locale: 'pt-BR', logo_version: null, onboarding_completed: true, auto_assign_available: false, ai_enabled: false, created_at: '2026-12-01T10:00:00Z',
    },
    membership: { id: 'm1', role: { id: 'r1', key: 'sdr', name: 'SDR / BDR' }, permissions },
    ...overrides,
  }
}

/** Renderiza com React Query e roteador em memória; `me` = null simula visitante. */
export function renderWithApp(routes: RouteObject[], { me = null, path = '/' }: { me?: Me | null; path?: string } = {}) {
  const queryClient = new QueryClient({ defaultOptions: { queries: { retry: false }, mutations: { retry: false } } })
  queryClient.setQueryData(meQueryKey, me)
  const router = createMemoryRouter(routes, { initialEntries: [path] })
  const result = render(
    <QueryClientProvider client={queryClient}>
      <RouterProvider router={router} />
    </QueryClientProvider>,
  )
  return { ...result, router, queryClient }
}

export const renderPage = (element: ReactElement, options?: { me?: Me | null; path?: string }) =>
  renderWithApp([{ path: '*', element }], options)

/** Mock de fetch que responde por "MÉTODO caminho". */
export function mockFetch(responses: Record<string, { status: number; body?: unknown }>) {
  const calls: Array<{ method: string; url: string; body: unknown }> = []
  const fetchMock = vi.fn(async (url: string, init?: RequestInit) => {
    const method = init?.method ?? 'GET'
    calls.push({ method, url, body: init?.body ? JSON.parse(String(init.body)) : undefined })
    const match = responses[`${method} ${url}`]
    if (!match) return new Response(JSON.stringify({ error: { code: 'not_found', message: 'sem mock' } }), { status: 404 })
    return new Response(match.body === undefined ? null : JSON.stringify(match.body), {
      status: match.status,
      headers: { 'Content-Type': 'application/json' },
    })
  })
  vi.stubGlobal('fetch', fetchMock)
  return { calls, fetchMock }
}
