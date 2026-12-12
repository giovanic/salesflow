import { createBrowserRouter, Navigate } from 'react-router'
import { AppLayout } from '@/components/layout/AppLayout'
import { AcceptInvitationPage } from '@/features/auth/AcceptInvitationPage'
import { ForgotPasswordPage } from '@/features/auth/ForgotPasswordPage'
import { LoginPage } from '@/features/auth/LoginPage'
import { ResetPasswordPage } from '@/features/auth/ResetPasswordPage'
import { SignUpPage } from '@/features/auth/SignUpPage'
import { AiSettingsPage } from '@/features/ai/AiSettingsPage'
import { CopilotPage } from '@/features/ai/CopilotPage'
import { AuditLogPage } from '@/features/audit/AuditLogPage'
import { CadenceEditorPage } from '@/features/cadences/CadenceEditorPage'
import { CadencesPage } from '@/features/cadences/CadencesPage'
import { CampaignDetailPage } from '@/features/campaigns/CampaignDetailPage'
import { CampaignsPage } from '@/features/campaigns/CampaignsPage'
import { CompaniesPage } from '@/features/crm/pages/CompaniesPage'
import { CompanyDetailPage } from '@/features/crm/pages/CompanyDetailPage'
import { ContactDetailPage } from '@/features/crm/pages/ContactDetailPage'
import { ContactsPage } from '@/features/crm/pages/ContactsPage'
import { LeadDetailPage } from '@/features/crm/pages/LeadDetailPage'
import { LeadsPage } from '@/features/crm/pages/LeadsPage'
import { DashboardPage } from '@/features/dashboard/DashboardPage'
import { DataPage } from '@/features/data/DataPage'
import { ImportPage } from '@/features/data/ImportPage'
import { ImportUploadPage } from '@/features/data/ImportUploadPage'
import { MembersPage } from '@/features/members/MembersPage'
import { OnboardingPage } from '@/features/onboarding/OnboardingPage'
import { OnboardingTeamPage } from '@/features/onboarding/OnboardingTeamPage'
import { OrganizationPickerPage } from '@/features/onboarding/OrganizationPickerPage'
import { OrganizationSettingsPage } from '@/features/organization/OrganizationSettingsPage'
import { PipelineSettingsPage } from '@/features/pipeline/PipelineSettingsPage'
import { SettingsLayout } from '@/features/organization/SettingsLayout'
import { ComingSoonPage } from '@/features/placeholder/ComingSoonPage'
import { RolesPage } from '@/features/roles/RolesPage'
import { InboxPage } from '@/features/inbox/InboxPage'
import { IntegrationsPage } from '@/features/integrations/IntegrationsPage'
import { MeetingsPage } from '@/features/meetings/MeetingsPage'
import { PlanPage } from '@/features/plan/PlanPage'
import { PrivacyRequestPage } from '@/features/privacy/PrivacyRequestPage'
import { PrivacySettingsPage } from '@/features/privacy/PrivacySettingsPage'
import { UnsubscribePage } from '@/features/public/UnsubscribePage'
import { ReportsPage } from '@/features/analytics/ReportsPage'
import { TeamsPage } from '@/features/teams/TeamsPage'
import { RequireAuth, RequireGuest, RequireOrganization, RequirePermission } from './guards'
import { navigation } from './navigation'
import { NotFoundPage } from './NotFoundPage'

const LEAD_READ = ['leads.read', 'leads.read_all']

export const routes = [
  {
    element: <RequireGuest />,
    children: [
      { path: '/entrar', element: <LoginPage /> },
      { path: '/cadastro', element: <SignUpPage /> },
      { path: '/esqueci-senha', element: <ForgotPasswordPage /> },
    ],
  },
  { path: '/redefinir-senha', element: <ResetPasswordPage /> },
  { path: '/convite/:token', element: <AcceptInvitationPage /> },
  { path: '/descadastro/:token', element: <UnsubscribePage /> },
  {
    element: <RequireAuth />,
    children: [
      { path: '/onboarding', element: <OnboardingPage /> },
      { path: '/organizacoes', element: <OrganizationPickerPage /> },
      {
        element: <RequireOrganization />,
        children: [
          { path: '/onboarding/equipe', element: <OnboardingTeamPage /> },
          {
            element: <AppLayout />,
            children: [
              { index: true, element: <DashboardPage /> },
              { path: '/leads', element: <RequirePermission permission={LEAD_READ}><LeadsPage /></RequirePermission> },
              { path: '/leads/:id', element: <RequirePermission permission={LEAD_READ}><LeadDetailPage /></RequirePermission> },
              { path: '/contatos', element: <RequirePermission permission="contacts.read"><ContactsPage /></RequirePermission> },
              { path: '/contatos/:id', element: <RequirePermission permission="contacts.read"><ContactDetailPage /></RequirePermission> },
              { path: '/empresas', element: <RequirePermission permission="companies.read"><CompaniesPage /></RequirePermission> },
              { path: '/empresas/:id', element: <RequirePermission permission="companies.read"><CompanyDetailPage /></RequirePermission> },
              { path: '/dados', element: <RequirePermission permission={['leads.import', 'data.export']}><DataPage /></RequirePermission> },
              { path: '/dados/importar', element: <RequirePermission permission="leads.import"><ImportUploadPage /></RequirePermission> },
              { path: '/dados/importacoes/:id', element: <RequirePermission permission="leads.import"><ImportPage /></RequirePermission> },
              { path: '/equipe', element: <RequirePermission permission="teams.read"><TeamsPage /></RequirePermission> },
              { path: '/reunioes', element: <RequirePermission permission="meetings.read"><MeetingsPage /></RequirePermission> },
              { path: '/relatorios', element: <RequirePermission permission="analytics.read"><ReportsPage /></RequirePermission> },
              { path: '/caixa-de-entrada', element: <RequirePermission permission="inbox.read"><InboxPage /></RequirePermission> },
              { path: '/caixa-de-entrada/:id', element: <RequirePermission permission="inbox.read"><InboxPage /></RequirePermission> },
              { path: '/campanhas', element: <RequirePermission permission="campaigns.read"><CampaignsPage /></RequirePermission> },
              { path: '/campanhas/:id', element: <RequirePermission permission="campaigns.read"><CampaignDetailPage /></RequirePermission> },
              { path: '/cadencias', element: <RequirePermission permission="campaigns.read"><CadencesPage /></RequirePermission> },
              { path: '/cadencias/:id', element: <RequirePermission permission="campaigns.read"><CadenceEditorPage /></RequirePermission> },
              { path: '/integracoes', element: <RequirePermission permission="integrations.manage"><IntegrationsPage /></RequirePermission> },
              { path: '/copilot', element: <RequirePermission permission="ai.use"><CopilotPage /></RequirePermission> },
              ...navigation
                .filter((item) => item.sprint)
                .map((item) => ({
                  path: item.to,
                  element: <RequirePermission permission={item.permission!}><ComingSoonPage item={item} /></RequirePermission>,
                })),
              {
                path: '/configuracoes',
                element: <SettingsLayout />,
                children: [
                  { index: true, element: <Navigate to="organizacao" replace /> },
                  { path: 'organizacao', element: <OrganizationSettingsPage /> },
                  { path: 'membros', element: <RequirePermission permission="members.read"><MembersPage /></RequirePermission> },
                  { path: 'funcoes', element: <RequirePermission permission="members.read"><RolesPage /></RequirePermission> },
                  { path: 'pipeline', element: <RequirePermission permission="crm.configure"><PipelineSettingsPage /></RequirePermission> },
                  { path: 'auditoria', element: <RequirePermission permission="audit_logs.read"><AuditLogPage /></RequirePermission> },
                  { path: 'privacidade', element: <RequirePermission permission="privacy.manage"><PrivacySettingsPage /></RequirePermission> },
                  { path: 'privacidade/solicitacoes/:id', element: <RequirePermission permission="privacy.manage"><PrivacyRequestPage /></RequirePermission> },
                  { path: 'plano', element: <RequirePermission permission="billing.manage"><PlanPage /></RequirePermission> },
                  { path: 'ia', element: <RequirePermission permission="organization.manage"><AiSettingsPage /></RequirePermission> },
                ],
              },
              { path: '*', element: <NotFoundPage /> },
            ],
          },
        ],
      },
    ],
  },
]

export const router = createBrowserRouter(routes)
