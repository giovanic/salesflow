import type { Meeting } from '@/lib/types'

export const buildMeeting = (overrides: Partial<Meeting> = {}): Meeting => ({
  id: 'm1', lead: { id: 'l1', name: 'Rita Alfa' }, booked_by: { id: 'u1', name: 'Ana Souza' }, assigned_to: { id: 'u2', name: 'Eduardo' },
  scheduled_at: '2026-12-04T17:00:00Z', duration_minutes: 30, location: null, notes: null, status: 'scheduled', outcome: null,
  canceled_reason: null, status_changed_at: null, can_edit: true, created_at: '2026-12-01T10:00:00Z', updated_at: '2026-12-01T10:00:00Z',
  ...overrides,
})
