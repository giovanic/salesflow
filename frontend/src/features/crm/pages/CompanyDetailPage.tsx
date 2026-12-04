import { useState } from 'react'
import { Link, useParams } from 'react-router'
import { Plus } from 'lucide-react'
import { Alert, Button, Card, CardHeader, ColorBadge, PageHeader, PageLoader } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { formatCnpj, formatCurrency } from '@/lib/format'
import { useCompany, useContacts, useLeads } from '../api'
import { DeleteRecordButton } from '../components/DeleteRecordButton'
import { DetailField, ExternalLink } from '../components/DetailField'
import { RecordTimeline } from '../components/RecordTimeline'
import { TagList } from '../components/TagList'
import { CompanyFormDialog } from '../forms/CompanyFormDialog'
import { ContactFormDialog } from '../forms/ContactFormDialog'
import { LeadFormDialog } from '../forms/LeadFormDialog'

export function CompanyDetailPage() {
  const { id = '' } = useParams()
  const { can, canAny } = useSession()
  const company = useCompany(id)
  const contacts = useContacts({ company_id: id, per_page: 50, sort: 'name' }, can('contacts.read'))
  const leads = useLeads({ company_id: id, per_page: 50 }, canAny(['leads.read', 'leads.read_all']))
  const [dialog, setDialog] = useState<'edit' | 'contact' | 'lead' | null>(null)

  if (company.isPending) return <PageLoader />
  if (company.isError) return <Alert tone="error">Empresa não encontrada.</Alert>
  const c = company.data
  const manage = can('companies.manage')

  return (
    <div className="space-y-6">
      <PageHeader
        title={c.name}
        description={<Link to="/empresas" className="hover:underline">← Empresas</Link>}
        actions={manage && <>
          <DeleteRecordButton resource="companies" id={c.id} name={c.name} redirectTo="/empresas" warning="Os contatos são desvinculados (não excluídos). Empresas com leads não podem ser excluídas." />
          <Button size="sm" variant="secondary" onClick={() => setDialog('edit')}>Editar</Button>
        </>}
      />
      <div className="grid gap-6 lg:grid-cols-[22rem_1fr]">
        <div className="space-y-6">
          <Card className="p-5">
            <dl className="grid grid-cols-2 gap-4">
              <DetailField label="CNPJ">{formatCnpj(c.document)}</DetailField>
              <DetailField label="Razão social">{c.legal_name}</DetailField>
              <DetailField label="Site"><ExternalLink href={c.website} /></DetailField>
              <DetailField label="Telefone">{c.phone}</DetailField>
              <DetailField label="Segmento">{c.segment}</DetailField>
              <DetailField label="Porte">{c.size && `${c.size} funcionários`}</DetailField>
              <DetailField label="Local">{[c.city, c.state].filter(Boolean).join(' / ')}</DetailField>
              <DetailField label="Origem">{c.source}</DetailField>
              <div className="col-span-2"><DetailField label="LinkedIn"><ExternalLink href={c.linkedin_url} /></DetailField></div>
              {c.tags.length > 0 && <div className="col-span-2"><DetailField label="Tags"><TagList tags={c.tags} /></DetailField></div>}
              {c.description && <div className="col-span-2"><DetailField label="Descrição"><span className="whitespace-pre-line">{c.description}</span></DetailField></div>}
            </dl>
          </Card>

          {can('contacts.read') && (
            <Card>
              <CardHeader title="Contatos" actions={can('contacts.manage') && <Button size="sm" variant="ghost" onClick={() => setDialog('contact')}><Plus className="size-4" aria-hidden="true" />Adicionar</Button>} />
              <ul className="divide-y divide-slate-100">
                {(contacts.data?.data ?? []).map((contact) => (
                  <li key={contact.id} className="px-5 py-3 text-sm">
                    <Link to={`/contatos/${contact.id}`} className="font-medium text-slate-900 hover:text-brand-700">{contact.name}</Link>
                    <p className="text-xs text-slate-500">{[contact.job_title, contact.email].filter(Boolean).join(' · ')}</p>
                  </li>
                ))}
                {contacts.data?.data.length === 0 && <li className="px-5 py-3 text-sm text-slate-500">Nenhum contato.</li>}
              </ul>
            </Card>
          )}

          {canAny(['leads.read', 'leads.read_all']) && (
            <Card>
              <CardHeader title="Leads" actions={can('leads.manage') && <Button size="sm" variant="ghost" onClick={() => setDialog('lead')}><Plus className="size-4" aria-hidden="true" />Novo lead</Button>} />
              <ul className="divide-y divide-slate-100">
                {(leads.data?.data ?? []).map((lead) => (
                  <li key={lead.id} className="flex items-center justify-between gap-2 px-5 py-3 text-sm">
                    <Link to={`/leads/${lead.id}`} className="font-medium text-slate-900 hover:text-brand-700">{lead.contact?.name ?? lead.name}</Link>
                    <span className="flex items-center gap-2 text-xs text-slate-500">{formatCurrency(lead.estimated_value)}<ColorBadge color={lead.stage.color}>{lead.stage.name}</ColorBadge></span>
                  </li>
                ))}
                {leads.data?.data.length === 0 && <li className="px-5 py-3 text-sm text-slate-500">Nenhum lead visível para você.</li>}
              </ul>
            </Card>
          )}
        </div>
        <RecordTimeline target={{ company_id: c.id }} resource="companies" id={c.id} canLog={manage} />
      </div>

      {dialog === 'edit' && <CompanyFormDialog company={c} onClose={() => setDialog(null)} />}
      {dialog === 'contact' && <ContactFormDialog company={c} onClose={() => setDialog(null)} />}
      {dialog === 'lead' && <LeadFormDialog defaults={{ company: c }} onClose={() => setDialog(null)} />}
    </div>
  )
}
