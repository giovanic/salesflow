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
