import { useState, type FormEvent } from 'react'
import { History, MessageSquarePlus, X } from 'lucide-react'
import { Alert, Button, Card, EmptyState, InputField, PageLoader, SelectField, Tabs, TextareaField } from '@/components/ui'
import { ApiError } from '@/lib/api'
import { formatDateTime, formatRelative } from '@/lib/format'
import type { Activity, ActivityKind, HistoryEvent } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useActivities, useCreateActivity, useDeleteActivity, useHistory, useUpdateActivity, type Target } from '../api'
import { activityKinds, fieldLabels, historyLabels } from '../labels'

type Resource = 'companies' | 'contacts' | 'leads'

/** Atividades (registradas por pessoas) e histórico (alterações automáticas) de um registro. */
export function RecordTimeline({ target, resource, id, canLog }: { target: Target; resource: Resource; id: string; canLog: boolean }) {
  const [tab, setTab] = useState<'activities' | 'history'>('activities')
  const activities = useActivities(target)
  const history = useHistory(resource, id)

  return (
    <Card>
      <Tabs
        label="Linha do tempo"
        value={tab}
        onChange={setTab}
        items={[
          { value: 'activities', label: 'Atividades', count: activities.data?.meta.pagination.total },
          { value: 'history', label: 'Histórico', count: history.data?.meta.pagination.total },
        ]}
      />
      {tab === 'activities' ? (
        <div>
          {canLog && <ActivityForm target={target} />}
          {activities.isPending ? (
            <PageLoader />
          ) : activities.data?.data.length === 0 ? (
            <EmptyState icon={MessageSquarePlus} title="Nenhuma atividade ainda" description={canLog ? 'Registre ligações, e-mails, reuniões, notas e tarefas.' : undefined} />
          ) : (
            <ul className="divide-y divide-slate-100">
              {activities.data?.data.map((activity) => <ActivityItem key={activity.id} activity={activity} />)}
            </ul>
          )}
        </div>
      ) : history.isPending ? (
        <PageLoader />
      ) : history.data?.data.length === 0 ? (
        <EmptyState icon={History} title="Sem histórico" />
      ) : (
        <ul className="divide-y divide-slate-100">
          {history.data?.data.map((event) => <HistoryItem key={event.id} event={event} />)}
        </ul>
      )}
    </Card>
  )
}

const kindOptions = Object.entries(activityKinds).map(([value, { label }]) => ({ value, label }))

export type ActivityDraft = { kind: ActivityKind; subject: string; body?: string | null; due_at?: string | null }

/** Formulário de atividade. `initial` preenche os campos (sugestão da IA); `due_at` no formato do datetime-local. */
export function ActivityForm({ target, initial, onDone }: { target: Target; initial?: ActivityDraft; onDone?: () => void }) {
  const create = useCreateActivity()
  const [kind, setKind] = useState<ActivityKind>(initial?.kind ?? 'call')
  const [subject, setSubject] = useState(initial?.subject ?? '')
  const [body, setBody] = useState(initial?.body ?? '')
  const [outcome, setOutcome] = useState('')
  const [dueAt, setDueAt] = useState(initial?.due_at ?? '')
  const [error, setError] = useState<string | null>(null)

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    setError(null)
    if (!subject.trim()) return setError('Informe o assunto.')
    if (kind === 'task' && !dueAt) return setError('Informe o prazo da tarefa.')
    try {
      await create.mutateAsync({
        ...target, kind, subject: subject.trim(), body: body.trim() || null, outcome: outcome.trim() || null,
        due_at: kind === 'task' ? new Date(dueAt).toISOString() : null,
      })
      setSubject('')
      setBody('')
      setOutcome('')
      setDueAt('')
      toast.success(kind === 'task' ? 'Tarefa criada' : 'Atividade registrada')
      onDone?.()
    } catch (err) {
      setError(err instanceof ApiError ? err.message : 'Erro inesperado.')
    }
  }

  return (
    <form onSubmit={submit} className="space-y-3 border-b border-slate-200 bg-slate-50/60 p-4" aria-label="Registrar atividade">
      {error && <Alert tone="error">{error}</Alert>}
      <div className="grid gap-3 sm:grid-cols-[10rem_1fr]">
        <SelectField label="Tipo" value={kind} onChange={(event) => setKind(event.target.value as ActivityKind)} options={kindOptions} />
        <InputField label="Assunto" value={subject} onChange={(event) => setSubject(event.target.value)} placeholder={kind === 'task' ? 'Ex.: Enviar proposta' : 'Ex.: Primeira ligação'} />
      </div>
      <TextareaField label="Descrição" rows={2} value={body} onChange={(event) => setBody(event.target.value)} />
      <div className="flex flex-wrap items-end gap-3">
        {kind === 'call' && (
          <div className="w-56"><InputField label="Resultado" value={outcome} onChange={(event) => setOutcome(event.target.value)} placeholder="Ex.: Atendeu, caixa postal" /></div>
        )}
        {kind === 'task' && (
          <div className="w-56"><InputField label="Prazo" type="datetime-local" value={dueAt} onChange={(event) => setDueAt(event.target.value)} /></div>
        )}
        <Button type="submit" size="sm" className="ml-auto" loading={create.isPending}>{kind === 'task' ? 'Criar tarefa' : 'Registrar'}</Button>
      </div>
    </form>
  )
}

function ActivityItem({ activity }: { activity: Activity }) {
  const update = useUpdateActivity()
  const remove = useDeleteActivity()
  const { icon: Icon, label } = activityKinds[activity.kind]
  const task = activity.kind === 'task'
  const done = Boolean(activity.completed_at)
  const [now] = useState(Date.now)
  const overdue = task && !done && activity.due_at && new Date(activity.due_at).getTime() < now

  const run = async (action: Promise<unknown>, message: string) => {
    try {
      await action
      toast.success(message)
    } catch (err) {
      toast.error(err instanceof ApiError ? err.message : 'Erro inesperado.')
    }
  }

  return (
    <li className="flex gap-3 px-5 py-4">
      <div className="mt-0.5 self-start rounded-full bg-slate-100 p-1.5 text-slate-500"><Icon className="size-4" aria-hidden="true" /></div>
      <div className="min-w-0 flex-1">
        <div className="flex flex-wrap items-baseline gap-x-2">
          {task && activity.mine ? (
            <label className="flex items-center gap-2 font-medium text-slate-900">
              <input type="checkbox" className="rounded border-slate-300 text-brand-600" checked={done}
                onChange={() => run(update.mutateAsync({ id: activity.id, completed: !done }), done ? 'Tarefa reaberta' : 'Tarefa concluída')} />
              <span className={done ? 'text-slate-400 line-through' : undefined}>{activity.subject}</span>
            </label>
          ) : (
            <p className="font-medium text-slate-900">{activity.subject}</p>
          )}
          <span className="text-xs text-slate-500">{label}{activity.outcome && ` · ${activity.outcome}`}</span>
        </div>
        {activity.body && <p className="mt-1 text-sm whitespace-pre-line text-slate-600">{activity.body}</p>}
        <p className="mt-1 text-xs text-slate-400">
          {activity.user?.name ?? 'Sistema'} · <time dateTime={activity.occurred_at} title={formatDateTime(activity.occurred_at)}>{formatRelative(task && activity.due_at ? activity.due_at : activity.occurred_at)}</time>
          {overdue && <span className="ml-1 font-medium text-red-600">atrasada</span>}
        </p>
      </div>
      {activity.mine && (
        <button type="button" className="self-start text-slate-300 hover:text-red-600" aria-label={`Excluir atividade ${activity.subject}`}
          onClick={() => run(remove.mutateAsync(activity.id), 'Atividade excluída')}>
          <X className="size-4" />
        </button>
      )}
    </li>
  )
}

function display(value: unknown, field?: string): string {
  if (value === null || value === undefined || value === '') return '—'
  if (field === 'scheduled_at' && typeof value === 'string') return formatDateTime(value)
  if (Array.isArray(value)) return value.length ? value.join(', ') : '—'
  return String(value)
}

// Como o lead chegou ao responsável; a troca manual não ganha complemento.
const assignmentVia: Record<string, string> = { auto_assign: 'por distribuição automática', bulk_assign: 'em lote' }

function HistoryItem({ event }: { event: HistoryEvent }) {
  const changes = Object.entries(event.changeset).filter(([field]) => field !== 'lost_reason')
  const lostReason = event.changeset.lost_reason
  return (
    <li className="px-5 py-3 text-sm">
      <p className="text-slate-900">
        <span className="font-medium">{historyLabels[event.action] ?? event.action}</span>
        {event.metadata.import_id ? <span className="text-slate-500"> via importação</span> : null}
        {assignmentVia[String(event.metadata.via)] && <span className="text-slate-500"> {assignmentVia[String(event.metadata.via)]}</span>}
      </p>
      {event.action !== 'created' && changes.length > 0 && (
        <ul className="mt-1 space-y-0.5 text-slate-600">
          {changes.map(([field, value]) => {
            const [before, after] = Array.isArray(value) && value.length === 2 ? value : [undefined, value]
            return (
              <li key={field}>
                <span className="text-slate-500">{fieldLabels[field] ?? field}:</span> {display(before, field)} → <span className="font-medium">{display(after, field)}</span>
              </li>
            )
          })}
          {typeof lostReason === 'string' && <li><span className="text-slate-500">Motivo:</span> {lostReason}</li>}
        </ul>
      )}
      <p className="mt-1 text-xs text-slate-400">{event.actor?.name ?? 'Sistema'} · {formatDateTime(event.created_at)}</p>
    </li>
  )
}
