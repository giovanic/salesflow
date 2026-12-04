import type { MeetingStatus } from '@/lib/types'

export const meetingStatusLabels: Record<MeetingStatus, string> = {
  scheduled: 'Agendada',
  held: 'Realizada',
  no_show: 'Não compareceu',
  canceled: 'Cancelada',
}

export const meetingStatusTones: Record<MeetingStatus, 'brand' | 'success' | 'warning' | 'neutral'> = {
  scheduled: 'brand',
  held: 'success',
  no_show: 'warning',
  canceled: 'neutral',
}

export const meetingStatusOptions = Object.entries(meetingStatusLabels).map(([value, label]) => ({ value, label }))
