import { useState } from 'react'
import { Link } from 'react-router'
import { Button, Card, CardHeader } from '@/components/ui'
import { GoalBar } from '@/features/analytics/GoalBar'
import { LogCallDialog } from '@/features/campaigns/LogCallDialog'
import { useMyOpenTasks } from '@/features/crm/api'
import { useMeetings } from '@/features/meetings/api'
import { zonedDay, zonedTime } from '@/features/meetings/time'
import { useGoals, useMetrics } from '@/features/teams/api'
import { goalPeriodStart } from '@/features/teams/periods'
import { cn } from '@/lib/cn'
import { formatRelative } from '@/lib/format'
import type { Activity } from '@/lib/types'

const allLink = (to: string, label: string) => <Link to={to} className="text-sm font-medium text-brand-700 hover:underline">{label}</Link>

/** Metas individuais do mês, com o progresso até agora. */
export function MyGoalsCard({ userId }: { userId?: string }) {
  const goals = useGoals('month', goalPeriodStart('month'))
  const metrics = useMetrics()
  const labels = Object.fromEntries((metrics.data ?? []).map((metric) => [metric.key, metric.label]))
  const mine = (goals.data ?? []).filter((goal) => goal.user?.id === userId)

  return (
    <Card>
      <CardHeader title="Minhas metas" description="Progresso no mês." actions={allLink('/relatorios', 'Relatórios')} />
      {mine.length === 0 ? (
        <p className="px-5 py-4 text-sm text-slate-500">{goals.isPending ? 'Carregando…' : 'Nenhuma meta sua neste mês.'}</p>
      ) : (
        <ul className="space-y-3 px-5 py-4">
          {mine.map((goal) => (
            <li key={goal.id}>
              <p className="mb-1 text-sm text-slate-700">{labels[goal.metric] ?? goal.metric}</p>
              <GoalBar progress={goal.progress ?? 0} target={goal.target} />
            </li>
          ))}
        </ul>
      )}
    </Card>
  )
}

/** Reuniões de hoje que a pessoa agendou ou vai conduzir. */
export function TodayMeetingsCard({ userId, timeZone }: { userId?: string; timeZone: string }) {
  const meetings = useMeetings({ upcoming: 1, per_page: 100 })
  const [now] = useState(Date.now)
  const today = zonedDay(new Date(now), timeZone)
  const mine = (meetings.data?.data ?? []).filter((meeting) =>
    zonedDay(meeting.scheduled_at, timeZone) === today && (meeting.booked_by?.id === userId || meeting.assigned_to?.id === userId))

  return (
    <Card>
      <CardHeader title="Minhas reuniões de hoje" actions={allLink('/reunioes', 'Todas')} />
      {mine.length === 0 ? (
        <p className="px-5 py-4 text-sm text-slate-500">{meetings.isPending ? 'Carregando…' : 'Nenhuma reunião hoje.'}</p>
      ) : (
        <ul className="divide-y divide-slate-100">
          {mine.map((meeting) => (
            <li key={meeting.id} className="flex items-center gap-3 px-5 py-2.5 text-sm">
              <span className="w-12 font-medium text-slate-900 tabular-nums">{zonedTime(meeting.scheduled_at, timeZone)}</span>
              <Link to={`/leads/${meeting.lead.id}`} className="flex-1 truncate text-slate-800 hover:text-brand-700">{meeting.lead.name}</Link>
              <span className="truncate text-xs text-slate-500">{meeting.assigned_to?.id === userId ? 'você conduz' : meeting.assigned_to?.name}</span>
            </li>
          ))}
        </ul>
      )}
    </Card>
  )
}

const taskLink = (task: Activity) =>
  task.lead_id ? `/leads/${task.lead_id}` : task.contact_id ? `/contatos/${task.contact_id}` : `/empresas/${task.company_id}`

/** Tarefas abertas da pessoa, das atrasadas para as que vencem depois. */
export function DueTasksCard() {
  const tasks = useMyOpenTasks()
  const [now] = useState(Date.now)
  const [calling, setCalling] = useState<Activity | null>(null)
  const list = tasks.data?.data ?? []
  const total = tasks.data?.meta.pagination.total ?? 0

  return (
    <Card>
      <CardHeader title="Tarefas vencendo" description={total > list.length ? `${list.length} de ${total} tarefas abertas.` : undefined} />
      {list.length === 0 ? (
        <p className="px-5 py-4 text-sm text-slate-500">{tasks.isPending ? 'Carregando…' : 'Nenhuma tarefa aberta.'}</p>
      ) : (
        <ul className="divide-y divide-slate-100">
          {list.map((task) => {
            const overdue = task.due_at !== null && new Date(task.due_at).getTime() < now
            return (
              <li key={task.id}>
                <Link to={taskLink(task)} className="flex items-center justify-between gap-3 px-5 py-2.5 text-sm hover:bg-slate-50">
                  <span className="truncate text-slate-800">{task.subject}</span>
                  {task.due_at && (
                    <span className={cn('shrink-0 text-xs', overdue ? 'font-medium text-red-700' : 'text-slate-500')}>
                      {overdue ? 'atrasada · ' : ''}{formatRelative(task.due_at)}
                    </span>
                  )}
                </Link>
                {task.call_phone && task.lead_id && (
                  <div className="flex items-center justify-between gap-3 px-5 pb-2.5 text-sm">
                    <a href={`tel:${task.call_phone}`} className="font-medium text-brand-700 hover:underline">{task.call_phone}</a>
                    <Button size="sm" variant="secondary" onClick={() => setCalling(task)}>Registrar ligação</Button>
                  </div>
                )}
              </li>
            )
          })}
        </ul>
      )}
      {calling?.lead_id && (
        <LogCallDialog lead={{ id: calling.lead_id, name: calling.subject, phone: calling.call_phone }} taskId={calling.id}
          onClose={() => setCalling(null)} />
      )}
    </Card>
  )
}
