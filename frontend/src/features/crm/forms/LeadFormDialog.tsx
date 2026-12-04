import { useState, type FormEvent } from 'react'
import { Alert, Button, Dialog, InputField, SelectField } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { ApiError } from '@/lib/api'
import type { Lead, LegalBasis } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useActiveMembers, usePipelineStages, useSaveLead, type LeadInput } from '../api'
import { RecordPicker, type PickedRecord } from '../components/RecordPicker'
import { TagInput } from '../components/TagInput'
import { AUTO_ASSIGN, autoAssignOption } from '../distribution'
import { legalBasisOptions } from '../labels'

type Mode = 'existing' | 'new'

/** Novo lead: contato e empresa existentes (busca) ou cadastrados aqui mesmo. */
export function LeadFormDialog({ onClose, onSaved, defaults }: {
  onClose: () => void
  onSaved?: (lead: Lead) => void
  defaults?: { contact?: PickedRecord; company?: PickedRecord; stageId?: string }
}) {
  const { can, user, organization } = useSession()
  const canAssign = can('leads.assign')
  const autoAssignAvailable = canAssign && Boolean(organization?.auto_assign_available)
  const stages = usePipelineStages()
  const members = useActiveMembers(canAssign)
  const save = useSaveLead()

  const [contactMode, setContactMode] = useState<Mode>(defaults?.contact || !can('contacts.manage') ? 'existing' : 'new')
  const [contact, setContact] = useState<PickedRecord | null>(defaults?.contact ?? null)
  const [newContact, setNewContact] = useState({ name: '', email: '', phone: '', job_title: '', legal_basis: 'legitimate_interest' })
  const [companyMode, setCompanyMode] = useState<Mode>('existing')
  const [company, setCompany] = useState<PickedRecord | null>(defaults?.company ?? null)
  const [newCompany, setNewCompany] = useState({ name: '', website: '' })
  const [stageId, setStageId] = useState(defaults?.stageId ?? '')
  const [ownerId, setOwnerId] = useState(user?.id ?? '')
  const [value, setValue] = useState('')
  const [source, setSource] = useState('')
  const [tags, setTags] = useState<string[]>([])
  const [error, setError] = useState<string | null>(null)

  const openStages = (stages.data ?? []).filter((stage) => stage.kind === 'open')

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    setError(null)
    const input: LeadInput = { source: source.trim() || null, tags }
    if (contactMode === 'existing' && contact) input.contact_id = contact.id
    if (contactMode === 'new' && newContact.name.trim()) input.contact = { ...newContact, legal_basis: newContact.legal_basis as LegalBasis }
    if (companyMode === 'existing' && company) input.company_id = company.id
    if (companyMode === 'new' && newCompany.name.trim()) input.company = newCompany
    if (!input.contact_id && !input.contact && !input.company_id && !input.company) return setError('Informe o contato ou a empresa do lead.')
    if (stageId) input.pipeline_stage_id = stageId
    if (ownerId === AUTO_ASSIGN) input.auto_assign = true
    else if (canAssign) input.owner_id = ownerId || null
    if (value) input.estimated_value = Number(value)
    try {
      const lead = await save.mutateAsync(input)
      if (!input.auto_assign) toast.success('Lead criado')
      else if (lead.owner) toast.success(`Lead criado e distribuído para ${lead.owner.name}`)
      else toast.error('Lead criado sem responsável: ninguém da equipe padrão está recebendo leads.')
      onSaved?.(lead)
      onClose()
    } catch (err) {
      setError(err instanceof ApiError ? err.message : 'Erro inesperado.')
    }
  }

  const modeToggle = (mode: Mode, setMode: (mode: Mode) => void, allowNew: boolean, noun: string) => (
    allowNew && (
      <button type="button" className="text-xs font-medium text-brand-700 hover:underline" onClick={() => setMode(mode === 'new' ? 'existing' : 'new')}>
        {mode === 'new' ? `Buscar ${noun} existente` : `Cadastrar ${noun} novo(a)`}
      </button>
    )
  )

  return (
    <Dialog open onClose={onClose} title="Novo lead" description="Ligue o lead a um contato, a uma empresa ou aos dois."
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button type="submit" form="lead-form" loading={save.isPending}>Criar lead</Button></>}>
      <form id="lead-form" onSubmit={submit} noValidate className="max-h-[65vh] space-y-4 overflow-y-auto pr-1">
        {error && <Alert tone="error">{error}</Alert>}

        <fieldset className="space-y-2">
          <div className="flex items-center justify-between">
            <legend className="text-xs font-semibold tracking-wide text-slate-500 uppercase">Contato</legend>
            {modeToggle(contactMode, setContactMode, can('contacts.manage'), 'contato')}
          </div>
          {contactMode === 'existing' ? (
            <RecordPicker kind="contacts" label="Contato" value={contact} onChange={setContact} />
          ) : (
            <div className="grid gap-3 sm:grid-cols-2">
              <InputField label="Nome do contato" value={newContact.name} onChange={(e) => setNewContact({ ...newContact, name: e.target.value })} />
              <InputField label="E-mail" type="email" value={newContact.email} onChange={(e) => setNewContact({ ...newContact, email: e.target.value })} />
              <InputField label="Telefone" value={newContact.phone} onChange={(e) => setNewContact({ ...newContact, phone: e.target.value })} />
              <InputField label="Cargo" value={newContact.job_title} onChange={(e) => setNewContact({ ...newContact, job_title: e.target.value })} />
              <SelectField label="Base legal (LGPD)" options={legalBasisOptions} value={newContact.legal_basis} onChange={(e) => setNewContact({ ...newContact, legal_basis: e.target.value })} />
            </div>
          )}
        </fieldset>

        <fieldset className="space-y-2">
          <div className="flex items-center justify-between">
            <legend className="text-xs font-semibold tracking-wide text-slate-500 uppercase">Empresa</legend>
            {modeToggle(companyMode, setCompanyMode, can('companies.manage'), 'empresa')}
          </div>
          {companyMode === 'existing' ? (
            <RecordPicker kind="companies" label="Empresa" value={company} onChange={setCompany} hint="Vazio: usa a empresa do contato, se houver." />
          ) : (
            <div className="grid gap-3 sm:grid-cols-2">
              <InputField label="Nome da empresa" value={newCompany.name} onChange={(e) => setNewCompany({ ...newCompany, name: e.target.value })} />
              <InputField label="Site" value={newCompany.website} onChange={(e) => setNewCompany({ ...newCompany, website: e.target.value })} />
            </div>
          )}
        </fieldset>

        <div className="grid gap-3 sm:grid-cols-2">
          <SelectField label="Etapa" placeholder="Primeira etapa" value={stageId} onChange={(e) => setStageId(e.target.value)}
            options={openStages.map((stage) => ({ value: stage.id, label: stage.name }))} />
          {canAssign && (
            <SelectField label="Responsável" placeholder="Sem responsável" value={ownerId} onChange={(e) => setOwnerId(e.target.value)}
              options={[...(autoAssignAvailable ? [autoAssignOption] : []), ...(members.data ?? []).map((member) => ({ value: member.id, label: member.name }))]} />
          )}
          <InputField label="Valor estimado (R$)" type="number" min={0} step="0.01" value={value} onChange={(e) => setValue(e.target.value)} />
          <InputField label="Origem" value={source} onChange={(e) => setSource(e.target.value)} placeholder="Ex.: Inbound, evento" />
        </div>
        <TagInput value={tags} onChange={setTags} />
      </form>
    </Dialog>
  )
}
