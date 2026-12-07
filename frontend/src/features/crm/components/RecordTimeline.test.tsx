import { screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { buildMe, mockFetch, renderPage } from '@/test/utils'
import type { HistoryEvent } from '@/lib/types'
import { RecordTimeline } from './RecordTimeline'

const page = <T,>(data: T[]) => ({ data, meta: { pagination: { page: 1, per_page: 50, total: data.length, total_pages: 1 } } })
const event = (id: string, action: string, metadata: Record<string, unknown>): HistoryEvent => ({
  id, action, metadata, changeset: action === 'owner_changed' ? { owner: ['Ana', 'Bruno'] } : {}, actor: null, created_at: '2026-12-04T10:00:00Z',
})

describe('RecordTimeline', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('diz como o lead chegou ao responsável', async () => {
    mockFetch({
      'GET /api/v1/activities?lead_id=l1&page=1&per_page=50': { status: 200, body: page([]) },
      'GET /api/v1/leads/l1/history?page=1&per_page=50': {
        status: 200,
        body: page([
          event('h1', 'created', { owner_id: 'u2', via: 'auto_assign' }),
          event('h2', 'owner_changed', { owner_id: 'u3', via: 'bulk_assign' }),
          event('h3', 'owner_changed', { owner_id: 'u4', via: 'manual' }),
        ]),
      },
    })
    renderPage(<RecordTimeline target={{ lead_id: 'l1' }} resource="leads" id="l1" canLog={false} />, { me: buildMe() })

    await userEvent.setup().click(await screen.findByRole('button', { name: /Histórico/ }))
    expect(await screen.findByText('por distribuição automática')).toBeInTheDocument()
    expect(screen.getByText('em lote')).toBeInTheDocument()
    expect(screen.getAllByText(/^(por distribuição automática|em lote)$/)).toHaveLength(2)
  })
})
