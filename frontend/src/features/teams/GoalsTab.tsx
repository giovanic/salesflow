import { useState } from 'react'
import { ChevronLeft, ChevronRight, Copy, Target } from 'lucide-react'
import { Alert, Button, Dialog, EmptyState, InputField, PageLoader, SelectField, Table, Td, Th } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { GoalBar } from '@/features/analytics/GoalBar'
import { useActiveMembers } from '@/features/crm/api'
import { ApiError } from '@/lib/api'
import type { Goal, Metric, MetricKey } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useCopyGoals, useDeleteGoal, useGoals, useMetrics, useSaveGoal, useTeams } from './api'
import { goalPeriodStart, periodLabel, shiftGoalPeriod, type GoalPeriod } from './periods'

const errorMessage = (error: unknown) => (error instanceof ApiError ? error.message : 'Erro inesperado. Tente novamente.')

type Target = { kind: 'team' | 'user'; id: string; name: string }
type Editing = { target: Target; metric: Metric; goal?: Goal }

/** Metas por período: linhas = equipes e pessoas, colunas = indicadores. */
export function GoalsTab() {
  const { can } = useSession()
  const canManage = can('teams.manage')
  const [period, setPeriod] = useState<GoalPeriod>('month')
  const [startsOn, setStartsOn] = useState(() => goalPeriodStart('month'))
  const [editing, setEditing] = useState<Editing | null>(null)
  const goals = useGoals(period, startsOn)
  const metrics = useMetrics()
  const teams = useTeams()
  const members = useActiveMembers(canManage)
  const copy = useCopyGoals()

  const changePeriod = (next: GoalPeriod) => {
    setPeriod(next)
    setStartsOn(goalPeriodStart(next))
  }

  const copyPrevious = async () => {
    try {
      const result = await copy.mutateAsync({ period, starts_on: startsOn })
      toast.success(result.copied === 0 ? 'Nenhuma meta nova para copiar' : `${result.copied} ${result.copied === 1 ? 'meta copiada' : 'metas copiadas'}`)
    } catch (error) {
      toast.error(errorMessage(error))
    }
  }

  const goalList = goals.data ?? []
  const goalFor = (target: Target, metric: MetricKey) =>
    goalList.find((goal) => goal.metric === metric && (target.kind === 'team' ? goal.team?.id : goal.user?.id) === target.id)

  // Quem gerencia vê todas as equipes e pessoas para definir metas; os demais, só quem tem meta.
  const targets: Target[] = canManage
    ? [
        ...(teams.data ?? []).map((team) => ({ kind: 'team' as const, id: team.id, name: team.name })),
        ...(members.data ?? []).map((person) => ({ kind: 'user' as const, id: person.id, name: person.name }))
          .sort((a, b) => a.name.localeCompare(b.name, 'pt-BR')),
      ]
    : uniqueTargets(goalList)

  return (
    <div>
      <div className="flex flex-wrap items-center justify-between gap-3 border-b border-slate-200 px-5 py-3">
        <div className="flex items-center gap-2">
          <SelectField label="Período" className="w-32" value={period} onChange={(event) => changePeriod(event.target.value as GoalPeriod)}
            options={[{ value: 'month', label: 'Mês' }, { value: 'week', label: 'Semana' }]} />
          <div className="mt-6 flex items-center gap-1">
            <Button size="sm" variant="ghost" aria-label="Período anterior" onClick={() => setStartsOn(shiftGoalPeriod(period, startsOn, -1))}>
              <ChevronLeft className="size-4" aria-hidden="true" />
            </Button>
            <span className="min-w-40 text-center text-sm font-medium text-slate-800">{upperFirst(periodLabel(period, startsOn))}</span>
            <Button size="sm" variant="ghost" aria-label="Próximo período" onClick={() => setStartsOn(shiftGoalPeriod(period, startsOn, 1))}>
              <ChevronRight className="size-4" aria-hidden="true" />
            </Button>
          </div>
        </div>
        {canManage && (
          <Button size="sm" variant="secondary" loading={copy.isPending} onClick={copyPrevious}>
            <Copy className="size-4" aria-hidden="true" />Copiar do período anterior
          </Button>
        )}
      </div>

      {goals.isPending || metrics.isPending ? (
        <PageLoader />
      ) : goals.isError ? (
        <div className="p-5"><Alert tone="error">{errorMessage(goals.error)}</Alert></div>
      ) : targets.length === 0 ? (
        <EmptyState icon={Target} title="Nenhuma meta neste período"
          description={canManage ? 'Crie equipes ou convide pessoas para definir metas.' : 'Seu gestor ainda não definiu metas para este período.'} />
      ) : (
        <div className="overflow-x-auto">
          <Table>
            <thead className="bg-slate-50">
              <tr>
                <Th className="sticky left-0 bg-slate-50">Equipe ou pessoa</Th>
                {metrics.data?.map((metric) => <Th key={metric.key} className="min-w-36">{metric.label}</Th>)}
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {targets.map((target) => (
                <tr key={`${target.kind}-${target.id}`}>
                  <Td className="sticky left-0 bg-white font-medium text-slate-900">
                    {target.name}
                    {target.kind === 'team' && <span className="ml-1.5 text-xs font-normal text-slate-400">equipe</span>}
                  </Td>
                  {metrics.data?.map((metric) => {
                    const goal = goalFor(target, metric.key)
                    const content = goal ? <GoalBar compact progress={goal.progress ?? 0} target={goal.target} /> : <span className="text-slate-300">—</span>
                    return (
                      <Td key={metric.key}>
                        {canManage ? (
                          <button type="button" className="w-full rounded px-1 py-0.5 text-left hover:bg-slate-50"
                            aria-label={`Meta de ${metric.label} para ${target.name}`} onClick={() => setEditing({ target, metric, goal })}>
                            {content}
                          </button>
                        ) : content}
                      </Td>
                    )
                  })}
                </tr>
              ))}
            </tbody>
          </Table>
        </div>
      )}
      {editing && <GoalDialog editing={editing} period={period} startsOn={startsOn} onClose={() => setEditing(null)} />}
    </div>
  )
}

const upperFirst = (text: string) => text.charAt(0).toUpperCase() + text.slice(1)

function uniqueTargets(goals: Goal[]): Target[] {
  const seen = new Map<string, Target>()
  for (const goal of goals) {
    const target: Target = goal.team ? { kind: 'team', ...goal.team } : { kind: 'user', ...goal.user! }
    seen.set(`${target.kind}-${target.id}`, target)
  }
  return [...seen.values()].sort((a, b) => (a.kind === b.kind ? a.name.localeCompare(b.name, 'pt-BR') : a.kind === 'team' ? -1 : 1))
}

function GoalDialog({ editing, period, startsOn, onClose }: { editing: Editing; period: GoalPeriod; startsOn: string; onClose: () => void }) {
  const save = useSaveGoal()
  const remove = useDeleteGoal()
  const [target, setTarget] = useState(String(editing.goal?.target ?? ''))
  const [error, setError] = useState<string | null>(null)

  const submit = async () => {
    setError(null)
    const value = Number(target)
    if (!Number.isInteger(value) || value <= 0) return setError('Informe um número inteiro maior que zero.')
    try {
      await save.mutateAsync({
        id: editing.goal?.id, metric: editing.metric.key, period, starts_on: startsOn, target: value,
        ...(editing.target.kind === 'team' ? { team_id: editing.target.id } : { user_id: editing.target.id }),
      })
      toast.success('Meta salva')
      onClose()
    } catch (err) {
      setError(errorMessage(err))
    }
  }

  const destroy = async () => {
    if (!editing.goal) return
    try {
      await remove.mutateAsync(editing.goal.id)
      toast.success('Meta removida')
      onClose()
    } catch (err) {
      setError(errorMessage(err))
    }
  }

  return (
    <Dialog open onClose={onClose} title={`${editing.metric.label} — ${editing.target.name}`} description={periodLabel(period, startsOn)}
      footer={
        <>
          {editing.goal && <Button variant="ghost" className="mr-auto text-red-700" loading={remove.isPending} onClick={destroy}>Remover meta</Button>}
          <Button variant="secondary" onClick={onClose}>Cancelar</Button>
          <Button loading={save.isPending} onClick={submit}>Salvar</Button>
        </>
      }>
      <div className="space-y-3">
        {error && <Alert tone="error">{error}</Alert>}
        <InputField label="Meta" type="number" min={1} step={1} value={target} onChange={(event) => setTarget(event.target.value)} autoFocus
          hint={editing.target.kind === 'team' ? 'O progresso soma os resultados de quem está na equipe hoje.' : undefined} />
      </div>
    </Dialog>
  )
}
