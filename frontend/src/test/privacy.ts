import type { PrivacyIncident, PrivacyMatch, PrivacyRequest, RetentionSettings } from '@/lib/types'

export const buildPrivacyRequest = (overrides: Partial<PrivacyRequest> = {}): PrivacyRequest => ({
  id: 'p1', kind: 'deletion', status: 'in_progress', subject_name: 'Ana Titular', subject_email: 'ana@cliente.com.br', subject_phone: null,
  received_at: '2026-12-01T12:00:00Z', received_via: 'email', due_on: '2026-12-16', overdue: false, identity_verified_at: null,
  identity_verified_by: null, contact_ids: [], contacts: [], notes: null, response: null, rejection_reason: null, completed_at: null,
  completed_by: null, report_available: false, report_expires_at: null, created_at: '2026-12-01T12:00:00Z', ...overrides,
})

export const buildPrivacyMatch = (overrides: Partial<PrivacyMatch> = {}): PrivacyMatch => ({
  id: 'c1', name: 'Ana Titular', email: 'ana@cliente.com.br', phone: null, company: { id: 'e1', name: 'Cliente SA', domain: null }, matched_by: ['email'],
  leads_count: 2, conversations_count: 1, meetings_count: 0, activities_count: 5, ...overrides,
})

export const buildPrivacyIncident = (overrides: Partial<PrivacyIncident> = {}): PrivacyIncident => ({
  id: 'i1', title: 'Planilha enviada por engano', status: 'open', risk_level: 'relevant', detected_at: '2026-12-09T15:00:00Z', occurred_at: null,
  description: 'Planilha com contatos foi para o destinatário errado.', data_categories: ['contact'], affected_subjects: 40, containment: null,
  anpd_notified_at: null, subjects_notified_at: null, notification_due_on: '2026-12-14', notification_pending: true, closed_at: null,
  created_by: null, created_at: '2026-12-09T15:30:00Z', ...overrides,
})

export const buildRetentionSettings = (overrides: Partial<RetentionSettings> = {}): RetentionSettings => ({
  ai_results_days: 180, message_bodies_months: null, inactive_contacts_months: null,
  fixed: [{ key: 'webhook_payloads', label: 'Avisos recebidos dos provedores', period: '30 dias' }],
  preview: { ai_results: 3, message_bodies: 0, inactive_contacts: 0 }, ...overrides,
})

export const pageOf = <T>(data: T[]) => ({
  status: 200, body: { data, meta: { pagination: { page: 1, per_page: 25, total: data.length, total_pages: 1 } } },
})
