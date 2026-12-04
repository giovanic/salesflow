import { render, screen, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import type { ProductivityRow } from '@/lib/types'
import { ProductivityTable } from './ProductivityTable'

const row = (name: string, held: number, goals: ProductivityRow['goals'] = []): ProductivityRow => ({
  user: { id: name, name }, team: { id: 't1', name: 'SDR Sul' }, goals,
  metrics: {
    activities: 1, calls: 1, meetings_booked: 1, meetings_held: held, leads_converted: 0, meetings_received: 0, meetings_attended: 0,
    open_leads: 0, leads_received: 0, stale_leads: 0,
  },
})

const metrics = [{ key: 'calls' as const, label: 'Ligações' }, { key: 'meetings_held' as const, label: 'Reuniões realizadas' }]
const names = () => within(screen.getAllByRole('rowgroup')[1]).getAllByRole('row').map((tr) => within(tr).getAllByRole('cell')[0].textContent)

describe('ProductivityTable', () => {
  it('ordena pela coluna clicada, do maior para o menor', async () => {
    render(<ProductivityTable rows={[row('Ana', 2), row('Bruno', 9), row('Carla', 5)]} metrics={metrics} />)
    expect(names()).toEqual(['Ana', 'Bruno', 'Carla'])

    await userEvent.setup().click(screen.getByRole('button', { name: 'Reuniões realizadas' }))
    expect(names()).toEqual(['Bruno', 'Carla', 'Ana'])
  })

  it('mostra a meta batida acima de 100%', () => {
    render(<ProductivityTable rows={[row('Ana', 12, [{ metric: 'meetings_held', target: 10, progress: 12, percent: 120 }])]} metrics={metrics} />)
    expect(screen.getByText('120%')).toBeInTheDocument()
  })
})
