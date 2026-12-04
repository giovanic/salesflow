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
  onboarding_completed: boolean
  created_at: string
}

export type Me = {
  user: User
  organizations: Array<{ id: string; name: string; slug: string; role: { key: string; name: string } }>
  current_organization: Organization | null
  membership: { id: string; role: RoleRef; permissions: string[] } | null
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
