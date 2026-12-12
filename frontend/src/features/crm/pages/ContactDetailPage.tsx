import { useState } from 'react'
import { Link, useNavigate, useParams } from 'react-router'
import { Plus } from 'lucide-react'
import { Alert, Button, Card, CardHeader, ColorBadge, PageHeader, PageLoader } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { RequestFormDialog } from '@/features/privacy/RequestFormDialog'
import { formatCurrency, formatDate } from '@/lib/format'
import { useContact, useLeads } from '../api'
import { DeleteRecordButton } from '../components/DeleteRecordButton'
import { DetailField, ExternalLink } from '../components/DetailField'
import { ContactConsentCard } from '../components/ContactConsentCard'
import { RecordTimeline } from '../components/RecordTimeline'
import { TagList } from '../components/TagList'
import { ContactFormDialog } from '../forms/ContactFormDialog'
import { LeadFormDialog } from '../forms/LeadFormDialog'
import { legalBasisLabels } from '../labels'

export function ContactDetailPage() {
  const { id = '' } = useParams()
  const { can, canAny } = useSession()
  const contact = useContact(id)
  const seesLeads = canAny(['leads.read', 'leads.read_all'])
  const leads = useLeads({ contact_id: id, per_page: 50 }, seesLeads)
  const navigate = useNavigate()
  const [dialog, setDialog] = useState<'edit' | 'lead' | 'privacy' | null>(null)

  if (contact.isPending) return <PageLoader />
  if (contact.isError) return <Alert tone="error">Contato não encontrado.</Alert>
  const c = contact.data
  // Contato anonimizado fica só para consulta: não há mais pessoa a quem ligar o que for escrito.
  const manage = can('contacts.manage') && !c.anonymized_at

  return (
    <div className="space-y-6">
      <PageHeader
        title={c.name}
        description={<Link to="/contatos" className="hover:underline">← Contatos</Link>}
        actions={<>
          {can('privacy.manage') && !c.anonymized_at && <Button size="sm" variant="ghost" onClick={() => setDialog('privacy')}>Solicitação LGPD</Button>}
          {manage && <>
            <DeleteRecordButton resource="contacts" id={c.id} name={c.name} redirectTo="/contatos" warning="Contatos com leads não podem ser excluídos." />
            <Button size="sm" variant="secondary" onClick={() => setDialog('edit')}>Editar</Button>
          </>}
        </>}
      />
      {c.anonymized_at && <Alert>Contato anonimizado em {formatDate(c.anonymized_at)}. Os dados da pessoa foram apagados e esta ficha é só para consulta.</Alert>}
      <div className="grid gap-6 lg:grid-cols-[22rem_1fr]">
        <div className="space-y-6">
          <Card className="p-5">
            <dl className="grid grid-cols-2 gap-4">
              <div className="col-span-2"><DetailField label="E-mail">{c.email && <a href={`mailto:${c.email}`} className="text-brand-700 hover:underline">{c.email}</a>}</DetailField></div>
              <DetailField label="Telefone">{c.phone}</DetailField>
              <DetailField label="Cargo">{c.job_title}</DetailField>
              <DetailField label="Empresa">{c.company && <Link to={`/empresas/${c.company.id}`} className="text-brand-700 hover:underline">{c.company.name}</Link>}</DetailField>
              <DetailField label="Origem">{c.source}</DetailField>
              <div className="col-span-2"><DetailField label="Base legal (LGPD)">{legalBasisLabels[c.legal_basis]}</DetailField></div>
              <div className="col-span-2"><DetailField label="LinkedIn"><ExternalLink href={c.linkedin_url} /></DetailField></div>
              {c.tags.length > 0 && <div className="col-span-2"><DetailField label="Tags"><TagList tags={c.tags} /></DetailField></div>}
              {c.notes && <div className="col-span-2"><DetailField label="Observações"><span className="whitespace-pre-line">{c.notes}</span></DetailField></div>}
            </dl>
          </Card>

          <ContactConsentCard contact={c} canEdit={manage} />

          {seesLeads && (
            <Card>
              <CardHeader title="Leads" actions={can('leads.manage') && !c.anonymized_at && <Button size="sm" variant="ghost" onClick={() => setDialog('lead')}><Plus className="size-4" aria-hidden="true" />Novo lead</Button>} />
              <ul className="divide-y divide-slate-100">
                {(leads.data?.data ?? []).map((lead) => (
                  <li key={lead.id} className="flex items-center justify-between gap-2 px-5 py-3 text-sm">
                    <Link to={`/leads/${lead.id}`} className="font-medium text-slate-900 hover:text-brand-700">{lead.company?.name ?? lead.name}</Link>
                    <span className="flex items-center gap-2 text-xs text-slate-500">{formatCurrency(lead.estimated_value)}<ColorBadge color={lead.stage.color}>{lead.stage.name}</ColorBadge></span>
                  </li>
                ))}
                {leads.data?.data.length === 0 && <li className="px-5 py-3 text-sm text-slate-500">Nenhum lead visível para você.</li>}
              </ul>
            </Card>
          )}
        </div>
        <RecordTimeline target={{ contact_id: c.id }} resource="contacts" id={c.id} canLog={manage} />
      </div>

      {dialog === 'privacy' && (
        <RequestFormDialog subject={{ name: c.name, email: c.email, phone: c.phone }} onClose={() => setDialog(null)}
          onSaved={(request) => navigate(`/configuracoes/privacidade/solicitacoes/${request.id}`)} />
      )}
      {dialog === 'edit' &&<ContactFormDialog contact={c} onClose={() => setDialog(null)} />}
      {dialog === 'lead' && <LeadFormDialog defaults={{ contact: c, company: c.company ?? undefined }} onClose={() => setDialog(null)} />}
    </div>
  )
}
