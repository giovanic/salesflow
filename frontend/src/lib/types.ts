export type RoleRef = { id: string; key: string; name: string }

export type User = { id: string; name: string; email: string; locale: string; platform_admin: boolean }

export type Organization = {
  id: string
  name: string
  slug: string
  status: 'active' | 'suspended'
  document: string | null
  segment: string | null
  company_size: string | null
  timezone: string
  locale: string
  /** Muda a cada logo enviado; `null` sem logo. */
  logo_version: string | null
  onboarding_completed: boolean
  /** Há equipe padrão com distribuição automática ligada. */
  auto_assign_available: boolean
  /** AI Copilot ligado na organização (Configurações › IA). */
  ai_enabled: boolean
  /** Solicitações de titulares a atender (só com `privacy.manage`). */
  privacy_requests_pending?: number
  created_at: string
}

export type Me = {
  user: User
  organizations: Array<{ id: string; name: string; slug: string; role: { key: string; name: string } }>
  current_organization: Organization | null
  membership: { id: string; role: RoleRef; permissions: string[] } | null
  /** Não lidas nas conversas abertas que a pessoa vê (nulo sem `inbox.read`). */
  inbox_unread?: number | null
}

export type Membership = {
  id: string
  status: 'active' | 'suspended'
  created_at: string
  user: { id: string; name: string; email: string }
  role: RoleRef
}

export type Invitation = {
  id: string
  email: string
  status: 'pending' | 'accepted' | 'revoked' | 'expired'
  expires_at: string
  created_at: string
  role: RoleRef
  invited_by: { id: string; name: string } | null
}

export type Role = RoleRef & {
  description: string | null
  system: boolean
  editable: boolean
  permissions: string[]
  members_count?: number
}

export type PermissionGroup = { group: string; permissions: Array<{ key: string; label: string }> }

export type AuditLog = {
  id: string
  action: string
  auditable_type: string | null
  auditable_id: string | null
  changeset: Record<string, unknown>
  metadata: Record<string, unknown>
  ip_address: string | null
  created_at: string
  actor: { id: string; name: string } | null
}

// --- CRM (Sprint 2) -----------------------------------------------------------------------

export type ColorToken = 'slate' | 'sky' | 'indigo' | 'violet' | 'amber' | 'emerald' | 'rose' | 'orange' | 'teal' | 'pink'

export type TagRef = { id: string; name: string; color: ColorToken }
export type Tag = TagRef & { usage_count?: number }

export type StageKind = 'open' | 'won' | 'lost'
export type PipelineStage = {
  id: string
  name: string
  kind: StageKind
  color: ColorToken
  position: number
  leads_count?: number
  estimated_value?: number
}
export type StageRef = Pick<PipelineStage, 'id' | 'name' | 'kind' | 'color'>

export type CompanyRef = { id: string; name: string; domain: string | null }
export type Company = CompanyRef & {
  legal_name: string | null
  document: string | null
  website: string | null
  phone: string | null
  segment: string | null
  size: string | null
  city: string | null
  state: string | null
  linkedin_url: string | null
  description: string | null
  source: string | null
  tags: TagRef[]
  contacts_count?: number
  leads_count?: number
  created_at: string
  updated_at: string
}

export type LegalBasis = 'legitimate_interest' | 'consent' | 'contract' | 'legal_obligation'

export type ContactRef = { id: string; name: string; email: string | null; phone: string | null; job_title: string | null }
export type Contact = ContactRef & {
  linkedin_url: string | null
  notes: string | null
  source: string | null
  legal_basis: LegalBasis
  company: CompanyRef | null
  tags: TagRef[]
  leads_count?: number
  /** Titular anonimizado (LGPD): só leitura. */
  anonymized_at?: string
  /** Só na ficha do contato. */
  consents?: Record<ConsentChannel, ContactConsent | null>
  suppressed?: Record<ConsentChannel, boolean>
  created_at: string
  updated_at: string
}

export type Lead = {
  id: string
  name: string
  status: StageKind
  contact: ContactRef | null
  company: CompanyRef | null
  stage: StageRef
  owner: { id: string; name: string } | null
  source: string | null
  estimated_value: number | null
  lost_reason: string | null
  notes: string | null
  tags: TagRef[]
  stage_changed_at: string
  last_activity_at: string | null
  /** Quem consulta pode editar (falso para o executivo que só vê o lead pela reunião). */
  can_edit?: boolean
  created_at: string
  updated_at: string
}

export type ActivityKind = 'note' | 'call' | 'email' | 'meeting' | 'whatsapp' | 'task'
export type Activity = {
  id: string
  kind: ActivityKind
  subject: string
  body: string | null
  outcome: string | null
  occurred_at: string
  due_at: string | null
  completed_at: string | null
  lead_id: string | null
  contact_id: string | null
  company_id: string | null
  user: { id: string; name: string } | null
  mine: boolean
  /** Tarefa criada por passo de cadência. */
  cadence_step_run_id?: string | null
  /** Tarefa de passo de ligação: o telefone do contato. */
  call_phone?: string | null
  created_at: string
}

export type HistoryEvent = {
  id: string
  action: string
  changeset: Record<string, unknown>
  metadata: Record<string, unknown>
  actor: { id: string; name: string } | null
  created_at: string
}

export type ImportKind = 'companies' | 'contacts' | 'leads'
export type ImportStatus = 'pending' | 'queued' | 'processing' | 'completed' | 'failed'
export type ImportPreviewRow = {
  line: number
  values: Record<string, string>
  outcome: 'created' | 'updated' | 'skipped' | 'failed'
  messages?: string[]
}
export type ImportOptions = {
  duplicate_strategy?: 'skip' | 'update'
  source?: string
  tags?: string[]
  legal_basis?: LegalBasis
  owner_id?: string
  auto_assign?: boolean
  pipeline_stage_id?: string
}
export type DataImport = {
  id: string
  kind: ImportKind
  status: ImportStatus
  filename: string
  headers: string[]
  mapping: Array<string | null>
  options: ImportOptions
  total_rows: number
  processed_rows: number
  created_count: number
  updated_count: number
  skipped_count: number
  failed_count: number
  row_errors?: Array<{ line: number; messages: string[] }>
  error_message: string | null
  sample?: string[][]
  fields?: Array<{ key: string; label: string }>
  preview?: ImportPreviewRow[]
  user: { id: string; name: string } | null
  started_at: string | null
  finished_at: string | null
  created_at: string
}

export type DataExport = {
  id: string
  resource: ImportKind
  status: 'queued' | 'processing' | 'completed' | 'failed'
  filters: Record<string, string>
  row_count: number | null
  error_message: string | null
  downloadable: boolean
  expires_at: string | null
  finished_at: string | null
  created_at: string
}

// --- Operação SDR (Sprint 3) ----------------------------------------------------------------

export type PersonRef = { id: string; name: string }

export type TeamMember = {
  user_id: string
  name: string
  receives_leads: boolean
  status: 'active' | 'suspended' | 'removed'
}

export type Team = {
  id: string
  name: string
  description: string | null
  manager: PersonRef | null
  auto_assign: boolean
  default: boolean
  members: TeamMember[]
  created_at: string
  updated_at: string
}

export type MetricKey =
  | 'activities' | 'calls' | 'meetings_booked' | 'meetings_held' | 'leads_converted' | 'meetings_received' | 'meetings_attended'
export type PortfolioKey = 'open_leads' | 'leads_received' | 'stale_leads'
export type Metric = { key: MetricKey; label: string }

export type Goal = {
  id: string
  metric: MetricKey
  period: 'week' | 'month'
  starts_on: string
  target: number
  user: PersonRef | null
  team: PersonRef | null
  progress: number | null
  percent: number | null
  created_at: string
  updated_at: string
}

export type MeetingStatus = 'scheduled' | 'held' | 'no_show' | 'canceled'
export type Meeting = {
  id: string
  lead: PersonRef
  booked_by: PersonRef | null
  assigned_to: PersonRef | null
  scheduled_at: string
  duration_minutes: number
  location: string | null
  notes: string | null
  status: MeetingStatus
  outcome: string | null
  canceled_reason: string | null
  status_changed_at: string | null
  can_edit?: boolean
  created_at: string
  updated_at: string
}

export type AnalyticsSummary = {
  period: { from: string; to: string }
  totals: Record<MetricKey, number>
  funnel: Array<{ stage: { id: string; name: string; kind: StageKind; color: ColorToken }; count: number; value: number }>
  converted: number
  lost: number
  lost_reasons: Array<{ reason: string; count: number }>
  meetings: Record<MeetingStatus, number> & { attendance_rate: number | null }
}

export type ProductivityRow = {
  user: PersonRef
  team: PersonRef | null
  metrics: Record<MetricKey | PortfolioKey, number>
  goals: Array<{ metric: MetricKey; target: number; progress: number; percent: number }>
}

// Comunicações (Sprint 4)

export type ChannelKind = 'email' | 'whatsapp'
export type ChannelProvider = 'sandbox' | 'smtp_imap' | 'whatsapp_cloud'

export type ChannelAccount = {
  id: string
  channel: ChannelKind
  provider: ChannelProvider
  name: string
  user: PersonRef | null
  default: boolean
  status: 'active' | 'error' | 'disabled'
  status_message: string | null
  daily_limit: number
  settings: Record<string, string | number | null | undefined> & { templates_count?: number }
  has_credentials: boolean
  webhook_url: string | null
  verify_token: string | null
  last_checked_at: string | null
  created_at: string
  updated_at: string
}

export type ConsentChannel = 'email' | 'whatsapp' | 'phone'

export type ContactConsent = {
  channel: ConsentChannel
  status: 'opted_in' | 'opted_out'
  source: string
  recorded_at: string
  recorded_by: PersonRef | null
}

export type Suppression = {
  id: string
  channel: ConsentChannel
  /** Nulo quando o titular foi anonimizado: o bloqueio continua, sem guardar o endereço. */
  address: string | null
  anonymized?: boolean
  reason: 'unsubscribed' | 'bounced' | 'complained' | 'manual' | 'whatsapp_opt_out' | 'erasure'
  notes: string | null
  created_by: PersonRef | null
  created_at: string
}

// --- Privacidade (Sprint 7) ---------------------------------------------------------------

export type PrivacyRequestKind = 'access' | 'information' | 'correction' | 'deletion' | 'opposition'
export type PrivacyRequestStatus = 'open' | 'in_progress' | 'completed' | 'rejected'
export type PrivacyRequestChannel = 'email' | 'phone' | 'form' | 'other'

export type PrivacyRequest = {
  id: string
  kind: PrivacyRequestKind
  status: PrivacyRequestStatus
  subject_name: string
  subject_email: string | null
  subject_phone: string | null
  received_at: string
  received_via: PrivacyRequestChannel
  /** Dia (AAAA-MM-DD) no fuso da organização. */
  due_on: string
  overdue: boolean
  identity_verified_at: string | null
  identity_verified_by: PersonRef | null
  contact_ids: string[]
  /** Só na página da solicitação. */
  contacts?: Array<{ id: string; name: string; anonymized: boolean }>
  notes: string | null
  response: string | null
  rejection_reason: string | null
  completed_at: string | null
  completed_by: PersonRef | null
  report_available: boolean
  report_expires_at: string | null
  created_at: string
}

export type PrivacyMatch = {
  id: string
  name: string
  email: string | null
  phone: string | null
  company: CompanyRef | null
  matched_by: Array<'email' | 'phone' | 'message'>
  leads_count: number
  conversations_count: number
  meetings_count: number
  activities_count: number
}

export type IncidentStatus = 'open' | 'contained' | 'closed'
export type IncidentRisk = 'low' | 'relevant'
export type IncidentCategory = 'identification' | 'contact' | 'communications' | 'commercial' | 'credentials' | 'other'

export type PrivacyIncident = {
  id: string
  title: string
  status: IncidentStatus
  risk_level: IncidentRisk
  detected_at: string
  occurred_at: string | null
  description: string
  data_categories: IncidentCategory[]
  affected_subjects: number | null
  containment: string | null
  anpd_notified_at: string | null
  subjects_notified_at: string | null
  notification_due_on: string
  notification_pending: boolean
  closed_at: string | null
  created_by: PersonRef | null
  created_at: string
}

export type RetentionSettings = {
  ai_results_days: number
  message_bodies_months: number | null
  inactive_contacts_months: number | null
  fixed: Array<{ key: string; label: string; period: string }>
  /** Quanto a próxima execução apagaria, por regra. */
  preview: Record<string, number>
}

// --- Plano (Sprint 7) ---------------------------------------------------------------------

export type PlanLimit = 'members' | 'leads' | 'campaigns' | 'messages' | 'integrations' | 'ai_credits'
/** Limites do plano; nulo = sem limite. Preço em reais por mês; nulo = sob consulta. */
export type Plan = { key: string; label: string; price: number | null } & Record<PlanLimit, number | null>
export type PlanUsage = { current: Plan; usage: Record<PlanLimit, number>; plans: Plan[] }

export type StepKind = 'email' | 'whatsapp' | 'call' | 'task'

export type CadenceStep = {
  id?: string
  position?: number
  kind: StepKind
  wait_minutes: number
  subject: string | null
  body: string | null
  template_name: string | null
  template_language: string | null
  template_params: string[]
  reply_in_thread: boolean
}

export type Cadence = {
  id: string
  name: string
  description: string | null
  status: 'draft' | 'active' | 'archived'
  /** 0 = domingo. */
  send_days: number[]
  send_start_minute: number
  send_end_minute: number
  stop_on_meeting: boolean
  /** Usada por campanha iniciada: os passos não mudam. */
  locked: boolean
  campaigns_count: number
  steps: CadenceStep[]
  created_at: string
  updated_at: string
}

export type WhatsappTemplate = { name: string; language: string; body?: string; params_count?: number; status?: string }

export type CadencePreviewStep = {
  position: number
  kind: StepKind
  day: number
  subject: string | null
  body: string | null
  template_name: string | null
  template_params: string[]
}

export type CampaignStatus = 'draft' | 'running' | 'paused' | 'finished'

export type CampaignSummary = { enrolled: number; active: number; contacted: number; replied: number; reply_rate: number | null }

export type Campaign = {
  id: string
  name: string
  description: string | null
  status: CampaignStatus
  cadence: { id: string; name: string; status: Cadence['status']; steps_count: number }
  owner: PersonRef | null
  started_at: string | null
  finished_at: string | null
  created_at: string
  updated_at: string
  summary?: CampaignSummary
}

export type MessageCounts = { sent: number; delivered: number; failed: number; bounced: number }

export type CampaignStats = {
  enrolled: number
  by_status: Record<string, number>
  stop_reasons: Record<string, number>
  messages: Record<ChannelKind, MessageCounts>
  contacted: number
  replied: number
  reply_rate: number | null
  meetings_booked: number
  converted: number
  opted_out: number
}

export type EnrollmentStatus = 'active' | 'paused' | 'completed' | 'stopped'
export type StopReason = 'replied' | 'meeting_booked' | 'lead_closed' | 'opted_out' | 'bounced' | 'manual' | 'campaign_finished' | 'contact_missing' | 'privacy'

export type CadenceEnrollment = {
  id: string
  status: EnrollmentStatus
  stop_reason: StopReason | null
  current_position: number
  next_run_at: string | null
  stopped_at: string | null
  completed_at: string | null
  campaign: { id: string; name: string; status: CampaignStatus }
  cadence: { id: string; name: string; steps_count: number }
  lead: PersonRef
  next_step: { position: number; kind: StepKind; subject: string | null; wait_minutes: number } | null
  created_at: string
  can_change?: boolean
}

export type AddLeadsResult = { added: number; skipped: Record<string, string[]> }

export type Conversation = {
  id: string
  channel: ChannelKind
  status: 'open' | 'closed'
  subject: string | null
  unread_count: number
  last_message_at: string | null
  last_inbound_at: string | null
  whatsapp_window_open: boolean | null
  contact: PersonRef
  lead: (PersonRef & { owner_id: string | null }) | null
  channel_account: { id: string; name: string; sandbox: boolean } | null
  preview?: string | null
  can_reply?: boolean
  messages?: Message[]
}

export type Message = {
  id: string
  direction: 'outbound' | 'inbound'
  channel: ChannelKind
  status: 'queued' | 'sending' | 'sent' | 'delivered' | 'read' | 'failed' | 'bounced' | 'canceled' | 'received'
  subject: string | null
  body: string | null
  template_name: string | null
  template_params: string[]
  from_address: string | null
  to_address: string | null
  sent_by: PersonRef | null
  error_code: string | null
  error_message: string | null
  step_run_id: string | null
  created_at: string
  sent_at: string | null
  delivered_at: string | null
  read_at: string | null
  received_at: string | null
}
