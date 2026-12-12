import { useState, type ReactNode } from 'react'
import { Link, useParams } from 'react-router'
import { Download } from 'lucide-react'
import { Alert, Badge, Button, Card, CardHeader, Dialog, InputField, PageLoader, TextareaField } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { DetailField } from '@/features/crm/components/DetailField'
import { zonedDay } from '@/features/meetings/time'
import { ApiError } from '@/lib/api'
import { formatDateTime, formatDay } from '@/lib/format'
import type { PrivacyMatch, PrivacyRequest } from '@/lib/types'
import { toast } from '@/stores/toast'
import { usePrivacyMatches, usePrivacyRequest, usePrivacyRequestAction, useSelectContacts } from './api'
import { dueLabel, isPending, matchedBy, requestChannels, requestKinds, requestStatuses } from './labels'

const errorMessage = (error: unknown) => (error instanceof ApiError ? error.message : 'Erro inesperado. Tente novamente.')

/** Atendimento de uma solicitação de titular, em passos: identidade → contatos → ação do tipo → resposta. */
export function PrivacyRequestPage() {
  const { id = '' } = useParams()
  const { organization } = useSession()
  const [now] = useState(() => new Date())
  // Validade do relatório na hora do pedido; enquanto ela não muda, o relatório novo ainda está sendo gerado.
  const [staleReport, setStaleReport] = useState<string | null>()
  const query = usePrivacyRequest(id, staleReport)

  if (query.isPending) return <PageLoader />
  if (query.isError) return <Alert tone="error">Solicitação não encontrada.</Alert>
  const request = query.data
  const pending = isPending(request)
  const verified = Boolean(request.identity_verified_at)
  const today = zonedDay(now, organization?.timezone ?? 'America/Sao_Paulo')

  return (
    <div className="space-y-6">
      <Card>
        <CardHeader title={`${requestKinds[request.kind].label} — ${request.subject_name}`}
          description={<Link to="/configuracoes/privacidade" className="hover:underline">← Solicitações de titulares</Link>}
          actions={<>
            <Badge tone={requestStatuses[request.status].tone}>{requestStatuses[request.status].label}</Badge>
            {pending && <Badge tone={request.overdue ? 'danger' : 'neutral'}>{dueLabel(request.due_on, today)}</Badge>}
          </>} />
        <dl className="grid gap-4 p-5 sm:grid-cols-3">
          <DetailField label="E-mail">{request.subject_email}</DetailField>
          <DetailField label="Telefone">{request.subject_phone}</DetailField>
          <DetailField label="Prazo">{formatDay(request.due_on)}</DetailField>
          <DetailField label="Recebida">{formatDateTime(request.received_at)} · {requestChannels[request.received_via]}</DetailField>
          {request.notes && <div className="sm:col-span-3"><DetailField label="Anotações internas"><span className="whitespace-pre-line">{request.notes}</span></DetailField></div>}
        </dl>
      </Card>

      <IdentityCard request={request} pending={pending} />
      {pending && <ContactsCard key={request.contact_ids.join()} request={request} disabled={!verified} />}
      <ActionCard request={request} pending={pending} disabled={!verified} 
        waitingReport={staleReport !== undefined && request.report_expires_at === staleReport} onReport={(waiting) => setStaleReport(waiting ? request.report_expires_at : undefined)} />
      <AnswerCard request={request} pending={pending} disabled={!verified} />
    </div>
  )
}

function Step({ title, description, disabled, children }: { title: string; description: string; disabled?: boolean; children: ReactNode }) {
  return (
    <Card>
      <CardHeader title={title} description={description} />
      <fieldset disabled={disabled} className="space-y-4 p-5 disabled:opacity-60">
        {disabled && <p className="text-sm text-slate-500">Confira a identidade do titular para liberar este passo.</p>}
        {children}
      </fieldset>
    </Card>
  )
}

function IdentityCard({ request, pending }: { request: PrivacyRequest; pending: boolean }) {
  const verify = usePrivacyRequestAction(request.id, 'verify_identity')
  return (
    <Step title="1. Identidade" description="Confirme, pelo canal em que o pedido chegou, que quem pediu é mesmo o titular.">
      {verify.isError && <Alert tone="error">{errorMessage(verify.error)}</Alert>}
      {request.identity_verified_at ? (
        <p className="text-sm text-slate-700">Conferida em {formatDateTime(request.identity_verified_at)}{request.identity_verified_by && ` por ${request.identity_verified_by.name}`}.</p>
      ) : pending ? (
        <Button size="sm" loading={verify.isPending} onClick={() => verify.mutate(undefined)}>Marcar identidade conferida</Button>
      ) : (
        <p className="text-sm text-slate-500">Não foi conferida.</p>
      )}
    </Step>
  )
}

const count = (value: number, one: string, many: string) => `${value} ${value === 1 ? one : many}`
const matchSummary = (match: PrivacyMatch) =>
  [count(match.leads_count, 'lead', 'leads'), count(match.activities_count, 'atividade', 'atividades'),
    count(match.conversations_count, 'conversa', 'conversas'), count(match.meetings_count, 'reunião', 'reuniões')].join(' · ')

function ContactsCard({ request, disabled }: { request: PrivacyRequest; disabled: boolean }) {
  const matches = usePrivacyMatches(request.id, !disabled)
  const select = useSelectContacts(request.id)
  const anonymized = (request.contacts ?? []).filter((contact) => contact.anonymized).map((contact) => contact.id)
  const current = request.contact_ids.filter((id) => !anonymized.includes(id))
  const [chosen, setChosen] = useState<string[]>(current)
  const toggle = (id: string) => setChosen((ids) => (ids.includes(id) ? ids.filter((item) => item !== id) : [...ids, id]))
  const changed = chosen.length !== current.length || chosen.some((id) => !current.includes(id))
  const found = matches.data?.contacts ?? []

  const save = async () => {
    try {
      await select.mutateAsync(chosen)
      toast.success('Contatos do titular salvos')
    } catch {
      // a mensagem vem de select.error
    }
  }

  return (
    <Step title="2. Contatos localizados" description="Marque os cadastros que são mesmo desta pessoa." disabled={disabled}>
      {select.isError && <Alert tone="error">{errorMessage(select.error)}</Alert>}
      {matches.isError && <Alert tone="error">Não foi possível procurar os contatos.</Alert>}
      {!disabled && matches.isPending && <PageLoader />}
      {matches.data && found.length === 0 && (
        <p className="text-sm text-slate-500">
          {anonymized.length > 0 ? 'Os contatos marcados já foram anonimizados e não há outros com estes dados.'
            : 'Nenhum contato com este e-mail ou telefone. Se não houver nada, responda isso ao titular.'}
        </p>
      )}
      {found.length > 0 && (
        <>
          <ul className="divide-y divide-slate-100 rounded-lg ring-1 ring-slate-200">
            {found.map((match) => (
              <li key={match.id}>
                <label className="flex items-start gap-3 px-4 py-3 text-sm">
                  <input type="checkbox" className="mt-0.5 rounded border-slate-300 text-brand-600" checked={chosen.includes(match.id)}
                    onChange={() => toggle(match.id)} />
                  <span>
                    <span className="font-medium text-slate-900">{match.name}</span>{match.company && <span className="text-slate-500"> · {match.company.name}</span>}
                    <span className="block text-xs text-slate-500">{[match.email, match.phone].filter(Boolean).join(' · ')}</span>
                    <span className="block text-xs text-slate-500">{match.matched_by.map((by) => matchedBy[by]).join(', ')} — {matchSummary(match)}</span>
                  </span>
                </label>
              </li>
            ))}
          </ul>
          <Button size="sm" variant="secondary" disabled={!changed} loading={select.isPending} onClick={save}>Salvar seleção</Button>
        </>
      )}
      {matches.data && matches.data.suppressions_count > 0 && (
        <p className="text-xs text-slate-500">O endereço informado já está bloqueado em {matches.data.suppressions_count} {matches.data.suppressions_count === 1 ? 'canal' : 'canais'}.</p>
      )}
    </Step>
  )
}

type ActionProps = { request: PrivacyRequest; pending: boolean; disabled: boolean }

function ActionCard({ waitingReport, onReport, ...props }: ActionProps & { waitingReport: boolean; onReport: (waiting: boolean) => void }) {
  switch (props.request.kind) {
    case 'access':
    case 'information': return <ReportAction {...props} waiting={waitingReport} onReport={onReport} />
    case 'correction': return <CorrectionAction {...props} />
    case 'deletion': return <DeletionAction {...props} />
    case 'opposition': return <OppositionAction {...props} />
  }
}

const CHOOSE_FIRST = 'Marque e salve os contatos do titular no passo 2.'

function ReportAction({ request, pending, disabled, waiting, onReport }: ActionProps & { waiting: boolean; onReport: (waiting: boolean) => void }) {
  const generate = usePrivacyRequestAction(request.id, 'report')
  const link = 'inline-flex h-8 items-center gap-1.5 rounded-lg px-3 text-sm font-medium text-slate-700 ring-1 ring-inset ring-slate-300 hover:bg-slate-50'
  return (
    <Step title="3. Relatório de acesso" description="Tudo o que a organização guarda sobre a pessoa e com quem compartilha." disabled={disabled}>
      {generate.isError && <Alert tone="error">{errorMessage(generate.error)}</Alert>}
      {request.report_available && (
        <div className="space-y-2">
          <div className="flex flex-wrap gap-2">
            <a className={link} href={`/api/v1/privacy_requests/${request.id}/report_download?file=html`}><Download className="size-4" aria-hidden="true" />Baixar para leitura (HTML)</a>
            <a className={link} href={`/api/v1/privacy_requests/${request.id}/report_download?file=json`}><Download className="size-4" aria-hidden="true" />Baixar dados (JSON)</a>
          </div>
          <p className="text-xs text-slate-500">Disponível até {formatDateTime(request.report_expires_at!)}. O envio ao titular é feito por você, pelo canal em que ele pediu.</p>
        </div>
      )}
      {pending && (
        <>
          {request.contact_ids.length === 0 && <p className="text-sm text-slate-500">{CHOOSE_FIRST}</p>}
          <Button size="sm" variant={request.report_available ? 'secondary' : 'primary'} disabled={request.contact_ids.length === 0}
            loading={generate.isPending || waiting}
            onClick={() => { onReport(true); generate.mutate(undefined, { onError: () => onReport(false) }) }}>
            {waiting ? 'Gerando…' : request.report_available ? 'Gerar de novo' : 'Gerar relatório'}
          </Button>
        </>
      )}
    </Step>
  )
}

function CorrectionAction({ request, disabled }: ActionProps) {
  return (
    <Step title="3. Correção" description="Corrija o dado na ficha do contato e descreva na resposta o que mudou." disabled={disabled}>
      {request.contacts?.length ? (
        <ul className="space-y-1 text-sm">
          {request.contacts.map((contact) => (
            <li key={contact.id}><Link to={`/contatos/${contact.id}`} className="font-medium text-brand-700 hover:underline">Abrir {contact.name}</Link></li>
          ))}
        </ul>
      ) : <p className="text-sm text-slate-500">{CHOOSE_FIRST}</p>}
    </Step>
  )
}

function DeletionAction({ request, pending, disabled }: ActionProps) {
  const [confirming, setConfirming] = useState(false)
  // Na ordem da seleção: a API confere o nome do primeiro.
  const contacts = request.contact_ids.flatMap((id) => request.contacts?.find((contact) => contact.id === id) ?? [])
  const remaining = contacts.filter((contact) => !contact.anonymized)
  return (
    <Step title="3. Anonimização" disabled={disabled}
      description="Apaga o que identifica a pessoa em contatos, leads, atividades, reuniões e mensagens. Os números dos relatórios não mudam e os endereços continuam bloqueados.">
      {contacts.length > 0 && remaining.length === 0 ? (
        <Alert tone="success">Os dados do titular foram anonimizados.</Alert>
      ) : contacts.length === 0 ? (
        <p className="text-sm text-slate-500">{CHOOSE_FIRST}</p>
      ) : pending && (
        <Button size="sm" variant="danger" onClick={() => setConfirming(true)}>Anonimizar {remaining.length === 1 ? remaining[0].name : `${remaining.length} contatos`}</Button>
      )}
      {confirming && <AnonymizeDialog request={request} name={contacts[0].name} count={remaining.length} onClose={() => setConfirming(false)} />}
    </Step>
  )
}

function AnonymizeDialog({ request, name, count, onClose }: { request: PrivacyRequest; name: string; count: number; onClose: () => void }) {
  const anonymize = usePrivacyRequestAction<Record<string, number>>(request.id, 'anonymize')
  const [typed, setTyped] = useState('')
  const matches = typed.trim().toLowerCase() === name.toLowerCase()

  const confirm = async () => {
    try {
      await anonymize.mutateAsync({ confirmation: typed.trim() })
      toast.success('Dados do titular anonimizados')
      onClose()
    } catch {
      // a mensagem vem de anonymize.error
    }
  }

  return (
    <Dialog open onClose={onClose} title={count === 1 ? `Anonimizar ${name}?` : `Anonimizar ${count} contatos?`}
      description="Não dá para desfazer. Nome, e-mail, telefone, notas e mensagens são apagados para sempre."
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button variant="danger" disabled={!matches} loading={anonymize.isPending} onClick={confirm}>Anonimizar</Button></>}>
      <div className="space-y-3">
        {anonymize.isError && <Alert tone="error">{errorMessage(anonymize.error)}</Alert>}
        <InputField label={`Digite "${name}" para confirmar`} value={typed} autoComplete="off" onChange={(event) => setTyped(event.target.value)} />
      </div>
    </Dialog>
  )
}

function OppositionAction({ request, pending, disabled }: ActionProps) {
  const suppress = usePrivacyRequestAction<{ suppressed: number }>(request.id, 'suppress')
  return (
    <Step title="3. Bloqueio de contato" disabled={disabled}
      description="Bloqueia e-mail, WhatsApp e ligação para os endereços informados e os dos contatos marcados, e para as cadências em andamento.">
      {suppress.isError && <Alert tone="error">{errorMessage(suppress.error)}</Alert>}
      {suppress.isSuccess && <Alert tone="success">{suppress.data.suppressed} {suppress.data.suppressed === 1 ? 'endereço bloqueado' : 'endereços bloqueados'}.</Alert>}
      {pending && <Button size="sm" loading={suppress.isPending} onClick={() => suppress.mutate(undefined)}>Bloquear em todos os canais</Button>}
    </Step>
  )
}

function AnswerCard({ request, pending, disabled }: ActionProps) {
  const complete = usePrivacyRequestAction(request.id, 'complete')
  const [response, setResponse] = useState(request.response ?? '')
  const [rejecting, setRejecting] = useState(false)

  if (!pending) {
    return (
      <Step title="4. Resposta" description={`Encerrada em ${formatDateTime(request.completed_at!)}${request.completed_by ? ` por ${request.completed_by.name}` : ''}.`}>
        <p className="text-sm whitespace-pre-line text-slate-700">{request.rejection_reason ?? request.response ?? 'Sem texto de resposta.'}</p>
      </Step>
    )
  }

  // Rejeitar não depende da identidade: "não confirmada" é um motivo comum.
  return (
    <Card>
      <CardHeader title="4. Resposta" description="Registre o que foi respondido ao titular. O SalesFlow não envia nada: a resposta sai pelo canal em que ele pediu." />
      <div className="space-y-4 p-5">
        {complete.isError && <Alert tone="error">{errorMessage(complete.error)}</Alert>}
        <TextareaField label="Resposta enviada" rows={3} maxLength={10_000} value={response} disabled={disabled} onChange={(event) => setResponse(event.target.value)} />
        <div className="flex gap-2">
          <Button size="sm" disabled={disabled || !response.trim()} loading={complete.isPending}
            onClick={() => complete.mutate({ response: response.trim() }, { onSuccess: () => toast.success('Solicitação concluída') })}>Concluir</Button>
          <Button size="sm" variant="secondary" onClick={() => setRejecting(true)}>Rejeitar</Button>
        </div>
      </div>
      {rejecting && <RejectDialog request={request} onClose={() => setRejecting(false)} />}
    </Card>
  )
}

function RejectDialog({ request, onClose }: { request: PrivacyRequest; onClose: () => void }) {
  const reject = usePrivacyRequestAction(request.id, 'reject')
  const [reason, setReason] = useState('')

  const confirm = async () => {
    try {
      await reject.mutateAsync({ rejection_reason: reason.trim() })
      toast.success('Solicitação rejeitada')
      onClose()
    } catch {
      // a mensagem vem de reject.error
    }
  }

  return (
    <Dialog open onClose={onClose} title="Rejeitar solicitação?" description="O motivo fica registrado e precisa ser informado ao titular."
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button variant="danger" disabled={!reason.trim()} loading={reject.isPending} onClick={confirm}>Rejeitar</Button></>}>
      <div className="space-y-3">
        {reject.isError && <Alert tone="error">{errorMessage(reject.error)}</Alert>}
        <TextareaField label="Motivo" rows={2} maxLength={1000} placeholder="Ex.: identidade não confirmada" value={reason} onChange={(event) => setReason(event.target.value)} />
      </div>
    </Dialog>
  )
}
