import { useState } from 'react'
import { Link } from 'react-router'
import { CalendarDays } from 'lucide-react'
import { Alert, Badge, Card, EmptyState, PageHeader, PageLoader, Pagination, Table, Tabs, Td, Th } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { useActiveMembers } from '@/features/crm/api'
import { FilterSelect } from '@/features/crm/components/SearchInput'
import { useUrlFilters } from '@/features/crm/useUrlFilters'
import type { Meeting } from '@/lib/types'
import { useMeetings } from './api'
import { meetingStatusLabels, meetingStatusOptions, meetingStatusTones } from './labels'
import { MeetingActions } from './MeetingStatusDialog'
import { dayHeading, zonedDay, zonedTime } from './time'

const FILTER_KEYS = ['status', 'from', 'to', 'booked_by_id', 'assigned_to_id'] as const
type FilterKey = (typeof FILTER_KEYS)[number]
type Filters = Record<FilterKey | 'aba' | 'page', string>
const UPCOMING_LIMIT = 100
const DEFAULT_TIMEZONE = 'America/Sao_Paulo'

const dateInputClass =
  'rounded-lg border-0 bg-white py-1.5 px-3 text-sm text-slate-700 ring-1 ring-slate-300 ring-inset focus:ring-2 focus:ring-brand-600 focus:outline-none'

/**
 * Próximas: agendadas de hoje em diante, agrupadas por dia (as de hoje que já começaram esperam resultado).
 * Todas: histórico com filtros na URL — os números dos relatórios apontam para cá.
 */
export function MeetingsPage() {
  const { can, organization } = useSession()
  const timeZone = organization?.timezone ?? DEFAULT_TIMEZONE
  const seesTeam = can('leads.read_all') || can('analytics.read_team')
  const [filters, , update] = useUrlFilters([...FILTER_KEYS, 'aba'] as const)
  // Link com filtro (vindo dos relatórios) abre direto em Todas.
  const tab = filters.aba === 'todas' || FILTER_KEYS.some((key) => filters[key]) ? 'all' : 'upcoming'

  const changeTab = (next: 'upcoming' | 'all') =>
    update(next === 'all' ? { aba: 'todas' } : Object.fromEntries([...FILTER_KEYS, 'aba'].map((key) => [key, ''])))
  // Mexer num filtro mantém a aba Todas, mesmo quando o último filtro é limpo.
  const setFilter = (key: FilterKey | 'page', value: string) => update({ [key]: value, aba: 'todas' })

  return (
    <div>
      <PageHeader title="Reuniões"
        description={seesTeam ? 'Reuniões agendadas pela equipe com os leads.' : 'Reuniões que você agendou ou vai conduzir.'} />
      <Card>
        <Tabs label="Visão" value={tab} onChange={changeTab} items={[{ value: 'upcoming', label: 'Próximas' }, { value: 'all', label: 'Todas' }]} />
        {tab === 'upcoming' ? <UpcomingList timeZone={timeZone} /> : <AllMeetings filters={filters} setFilter={setFilter} seesTeam={seesTeam} timeZone={timeZone} />}
      </Card>
    </div>
  )
}

function UpcomingList({ timeZone }: { timeZone: string }) {
  const meetings = useMeetings({ upcoming: 1, per_page: UPCOMING_LIMIT })
  const [now] = useState(Date.now)
  if (meetings.isPending) return <PageLoader />
  if (meetings.isError) return <div className="p-5"><Alert tone="error">Não foi possível carregar as reuniões.</Alert></div>
  if (meetings.data.data.length === 0) {
    return <EmptyState icon={CalendarDays} title="Nenhuma reunião agendada" description="Agende reuniões pela ficha do lead." />
  }

  const today = zonedDay(new Date(now), timeZone)
  const groups = new Map<string, Meeting[]>()
  for (const meeting of meetings.data.data) {
    const day = zonedDay(meeting.scheduled_at, timeZone)
    groups.set(day, [...(groups.get(day) ?? []), meeting])
  }
  const total = meetings.data.meta.pagination.total

  return (
    <div>
      {[...groups].map(([day, items]) => {
        const heading = dayHeading(day, today)
        return (
          <section key={day} aria-label={heading}>
            <h2 className="border-b border-slate-100 bg-slate-50 px-5 py-2 text-xs font-semibold tracking-wide text-slate-600 uppercase">
              {heading} <span className="font-normal text-slate-400">· {items.length}</span>
            </h2>
            <ul className="divide-y divide-slate-100">
              {items.map((meeting) => (
                <li key={meeting.id} className="flex flex-wrap items-center gap-x-4 gap-y-1 px-5 py-3 text-sm">
                  <span className="w-12 font-medium text-slate-900 tabular-nums">{zonedTime(meeting.scheduled_at, timeZone)}</span>
                  <div className="min-w-48 flex-1">
                    <Link to={`/leads/${meeting.lead.id}`} className="font-medium text-slate-900 hover:text-brand-700">{meeting.lead.name}</Link>
                    <p className="text-xs text-slate-500">
                      {meeting.assigned_to?.name ?? 'Sem executivo'} · agendada por {meeting.booked_by?.name ?? '—'} · {meeting.duration_minutes} min
                      {meeting.location && <> · <span className="break-all">{meeting.location}</span></>}
                    </p>
                  </div>
                  <MeetingActions meeting={meeting} />
                </li>
              ))}
            </ul>
          </section>
        )
      })}
      {total > UPCOMING_LIMIT && (
        <p className="border-t border-slate-200 px-5 py-3 text-sm text-slate-500">
          Mostrando as {UPCOMING_LIMIT} mais próximas de {total}. Use a aba Todas para filtrar por período.
        </p>
      )}
    </div>
  )
}


function AllMeetings({ filters, setFilter, seesTeam, timeZone }: {
  filters: Filters
  setFilter: (key: FilterKey | 'page', value: string) => void
  seesTeam: boolean
  timeZone: string
}) {
  const members = useActiveMembers(seesTeam)
  const meetings = useMeetings({
    status: filters.status, from: filters.from, to: filters.to, booked_by_id: filters.booked_by_id,
    assigned_to_id: filters.assigned_to_id, page: Number(filters.page), per_page: 50,
  })
  const people = (members.data ?? []).map((member) => ({ value: member.id, label: member.name }))

  return (
    <div>
      <div className="flex flex-wrap items-center gap-2 border-b border-slate-200 px-5 py-3">
        <FilterSelect label="Situação" value={filters.status} onChange={(value) => setFilter('status', value)}
          options={[{ value: '', label: 'Todas as situações' }, ...meetingStatusOptions]} />
        <label className="flex items-center gap-1.5 text-sm text-slate-600">
          De <input type="date" aria-label="De" className={dateInputClass} value={filters.from} onChange={(event) => setFilter('from', event.target.value)} />
        </label>
        <label className="flex items-center gap-1.5 text-sm text-slate-600">
          até <input type="date" aria-label="Até" className={dateInputClass} value={filters.to} onChange={(event) => setFilter('to', event.target.value)} />
        </label>
        {seesTeam && (
          <>
            <FilterSelect label="Agendada por" value={filters.booked_by_id} onChange={(value) => setFilter('booked_by_id', value)}
              options={[{ value: '', label: 'Agendadas por todos' }, ...people]} />
            <FilterSelect label="Executivo" value={filters.assigned_to_id} onChange={(value) => setFilter('assigned_to_id', value)}
              options={[{ value: '', label: 'Todos os executivos' }, ...people]} />
          </>
        )}
      </div>
      {meetings.isPending ? (
        <PageLoader />
      ) : meetings.isError ? (
        <div className="p-5"><Alert tone="error">Não foi possível carregar as reuniões.</Alert></div>
      ) : meetings.data.data.length === 0 ? (
        <EmptyState icon={CalendarDays} title="Nenhuma reunião encontrada" description="Ajuste os filtros ou o período." />
      ) : (
        <>
          <Table>
            <thead className="bg-slate-50"><tr>
              <Th>Data</Th><Th>Lead</Th><Th>Agendada por</Th><Th>Executivo</Th><Th>Situação</Th><Th className="text-right">Ações</Th>
            </tr></thead>
            <tbody className="divide-y divide-slate-100">
              {meetings.data.data.map((meeting) => (
                <tr key={meeting.id} className="hover:bg-slate-50">
                  <Td className="whitespace-nowrap tabular-nums">
                    {zonedDay(meeting.scheduled_at, timeZone).split('-').reverse().join('/')} {zonedTime(meeting.scheduled_at, timeZone)}
                  </Td>
                  <Td><Link to={`/leads/${meeting.lead.id}`} className="font-medium text-slate-900 hover:text-brand-700">{meeting.lead.name}</Link></Td>
                  <Td>{meeting.booked_by?.name ?? '—'}</Td>
                  <Td>{meeting.assigned_to?.name ?? '—'}</Td>
                  <Td>
                    <Badge tone={meetingStatusTones[meeting.status]}>{meetingStatusLabels[meeting.status]}</Badge>
                    {(meeting.outcome || meeting.canceled_reason) && (
                      <p className="mt-0.5 text-xs text-slate-500">{meeting.outcome ?? meeting.canceled_reason}</p>
                    )}
                  </Td>
                  <Td><MeetingActions meeting={meeting} /></Td>
                </tr>
              ))}
            </tbody>
          </Table>
          <Pagination meta={meetings.data.meta.pagination} noun="reuniões" onPage={(page) => setFilter('page', String(page))} />
        </>
      )}
    </div>
  )
}
