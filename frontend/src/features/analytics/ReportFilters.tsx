import { DateFilter, FilterSelect } from '@/features/crm/components/SearchInput'
import { useActiveMembers } from '@/features/crm/api'
import { useTeams } from '@/features/teams/api'
import { presetLabels } from '@/features/teams/periods'

export type ReportFilterKey = 'preset' | 'from' | 'to' | 'team_id' | 'user_id'
export type ReportFilterValues = Record<ReportFilterKey, string>

/** Período, equipe e pessoa, numa linha acima dos números. Equipe e pessoa só para quem vê a equipe. */
export function ReportFilters({ filters, range, seesTeam, showPerson = true, onChange }: {
  filters: ReportFilterValues
  range: { from: string; to: string }
  seesTeam: boolean
  /** Sem o filtro de pessoa (os insights olham a equipe inteira). */
  showPerson?: boolean
  onChange: (values: Partial<ReportFilterValues>) => void
}) {
  const teams = useTeams(seesTeam)
  const members = useActiveMembers(seesTeam && showPerson)
  const preset = filters.preset || 'month'

  return (
    <div className="mb-4 flex flex-wrap items-center gap-2">
      <FilterSelect label="Período" value={preset}
        // Ao passar para Personalizado, as datas partem do período que estava na tela.
        onChange={(value) => onChange(value === 'custom' ? { preset: value, ...range } : { preset: value === 'month' ? '' : value, from: '', to: '' })}
        options={Object.entries(presetLabels).map(([value, label]) => ({ value, label }))} />
      {preset === 'custom' && (
        <>
          <DateFilter label="De" value={filters.from} onChange={(value) => onChange({ from: value })} />
          <DateFilter label="Até" value={filters.to} onChange={(value) => onChange({ to: value })} />
        </>
      )}
      {seesTeam && (
        <>
          <FilterSelect label="Equipe" value={filters.team_id} onChange={(value) => onChange({ team_id: value })}
            options={[{ value: '', label: 'Todas as equipes' }, ...(teams.data ?? []).map((team) => ({ value: team.id, label: team.name }))]} />
          {showPerson && (
            <FilterSelect label="Pessoa" value={filters.user_id} onChange={(value) => onChange({ user_id: value })}
              options={[{ value: '', label: 'Todas as pessoas' }, ...(members.data ?? []).map((member) => ({ value: member.id, label: member.name }))]} />
          )}
        </>
      )}
    </div>
  )
}
