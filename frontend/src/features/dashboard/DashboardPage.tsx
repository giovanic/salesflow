import { Link } from 'react-router'
import { CheckCircle2, Circle, Clock, ShieldCheck, Users } from 'lucide-react'
import { Card, CardHeader, PageHeader } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { useLeads } from '@/features/crm/api'
import { useInvitations, useMemberships, useRoles } from '@/features/members/api'
import type { LucideIcon } from 'lucide-react'

function Stat({ label, value, icon: Icon, to }: { label: string; value: number | undefined; icon: LucideIcon; to: string }) {
  return (
    <Link to={to} className="block rounded-xl bg-white p-5 shadow-sm ring-1 ring-slate-200 transition hover:ring-brand-200">
      <div className="flex items-center justify-between">
        <p className="text-sm text-slate-500">{label}</p>
        <Icon className="size-4 text-slate-400" aria-hidden="true" />
      </div>
      <p className="mt-2 text-3xl font-semibold tabular-nums text-slate-900">{value ?? '—'}</p>
    </Link>
  )
}

export function DashboardPage() {
  const { user, organization, can, canAny } = useSession()
  const canReadMembers = can('members.read')
  const members = useMemberships(1)
  const invitations = useInvitations(canReadMembers)
  const roles = useRoles()
  const leads = useLeads({ per_page: 1 }, canAny(['leads.read', 'leads.read_all']))

  const memberCount = canReadMembers ? members.data?.meta.pagination.total : undefined
  const pendingInvites = canReadMembers ? invitations.data?.meta.pagination.total : undefined
  const customRoles = roles.data?.filter((role) => !role.system).length

  const checklist = [
    { done: true, label: 'Criar a organização', to: '/configuracoes/organizacao' },
    { done: (memberCount ?? 0) > 1 || (pendingInvites ?? 0) > 0, label: 'Convidar a equipe', to: '/configuracoes/membros' },
    { done: Boolean(organization?.segment && organization?.company_size), label: 'Completar o perfil da empresa', to: '/configuracoes/organizacao' },
    { done: (leads.data?.meta.pagination.total ?? 0) > 0, label: 'Cadastrar ou importar os primeiros leads', to: can('leads.import') ? '/dados/importar?tipo=leads' : '/leads' },
  ]

  return (
    <div>
      <PageHeader title={`Olá, ${user?.name.split(' ')[0] ?? ''}`} description={`Visão geral de ${organization?.name ?? ''}.`} />

      <div className="grid gap-4 sm:grid-cols-3">
        <Stat label="Membros" value={memberCount} icon={Users} to="/configuracoes/membros" />
        <Stat label="Convites pendentes" value={pendingInvites} icon={Clock} to="/configuracoes/membros" />
        <Stat label="Funções personalizadas" value={customRoles} icon={ShieldCheck} to="/configuracoes/funcoes" />
      </div>

      <div className="mt-6 grid gap-6 lg:grid-cols-2">
        <Card>
          <CardHeader title="Primeiros passos" description="Prepare a operação antes de começar a prospectar." />
          <ul className="divide-y divide-slate-100">
            {checklist.map((item) => (
              <li key={item.label}>
                <Link to={item.to} className="flex items-center gap-3 px-5 py-3 text-sm hover:bg-slate-50">
                  {item.done ? (
                    <CheckCircle2 className="size-5 text-emerald-600" aria-label="Concluído" />
                  ) : (
                    <Circle className="size-5 text-slate-300" aria-label="Pendente" />
                  )}
                  <span className={item.done ? 'text-slate-500 line-through' : 'text-slate-800'}>{item.label}</span>
                </Link>
              </li>
            ))}
          </ul>
        </Card>
        <Card>
          <CardHeader title="Indicadores comerciais" description="Leads, reuniões, conversão e pipeline." />
          <p className="px-5 py-6 text-sm text-slate-500">
            Os indicadores chegam com a operação SDR (Sprint 3), calculados sobre os leads, atividades e reuniões
            reais, com filtros por período, equipe, SDR, campanha, origem e segmento. Enquanto isso, o andamento
            dos leads está no quadro do pipeline.
          </p>
        </Card>
      </div>
    </div>
  )
}
