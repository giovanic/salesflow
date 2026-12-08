import { useState } from 'react'
import { Badge, Button, Card, CardHeader } from '@/components/ui'
import { PrepareMeetingButton } from '@/features/ai/MeetingPrepDialog'
import { useSession } from '@/features/auth/session'
import type { PersonRef } from '@/lib/types'
import { useMeetings } from './api'
import { meetingStatusLabels, meetingStatusTones } from './labels'
import { MeetingFormDialog } from './MeetingFormDialog'
import { MeetingActions } from './MeetingStatusDialog'
import { zonedDay, zonedTime } from './time'

/** Reuniões do lead na ficha. Um lead tem no máximo uma reunião agendada por vez. */
export function LeadMeetingsCard({ lead }: { lead: PersonRef }) {
  const { can, organization } = useSession()
  const timeZone = organization?.timezone ?? 'America/Sao_Paulo'
  const meetings = useMeetings({ lead_id: lead.id, per_page: 20 })
  const [scheduling, setScheduling] = useState(false)
  const list = meetings.data?.data ?? []
  const canSchedule = can('meetings.manage') && meetings.isSuccess && !list.some((meeting) => meeting.status === 'scheduled')

  return (
    <Card>
      <CardHeader title="Reuniões"
        actions={canSchedule && <Button size="sm" variant="secondary" onClick={() => setScheduling(true)}>Agendar reunião</Button>} />
      {list.length === 0 ? (
        <p className="px-5 py-4 text-sm text-slate-500">{meetings.isPending ? 'Carregando…' : 'Nenhuma reunião com este lead.'}</p>
      ) : (
        <ul className="divide-y divide-slate-100">
          {list.map((meeting) => (
            <li key={meeting.id} className="space-y-1.5 px-5 py-3 text-sm">
              <div className="flex items-center justify-between gap-2">
                <span className="font-medium text-slate-900 tabular-nums">
                  {zonedDay(meeting.scheduled_at, timeZone).split('-').reverse().join('/')} {zonedTime(meeting.scheduled_at, timeZone)}
                </span>
                <Badge tone={meetingStatusTones[meeting.status]}>{meetingStatusLabels[meeting.status]}</Badge>
              </div>
              <p className="text-xs text-slate-500">
                {meeting.assigned_to?.name ?? 'Sem executivo'} · agendada por {meeting.booked_by?.name ?? '—'}
                {(meeting.outcome || meeting.canceled_reason) && <> · {meeting.outcome ?? meeting.canceled_reason}</>}
              </p>
              <div className="flex flex-wrap justify-end gap-1"><PrepareMeetingButton meeting={meeting} /><MeetingActions meeting={meeting} /></div>
            </li>
          ))}
        </ul>
      )}
      {scheduling && <MeetingFormDialog lead={lead} onClose={() => setScheduling(false)} />}
    </Card>
  )
}
