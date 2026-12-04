import { createBrowserRouter, Navigate } from 'react-router'
import { AppLayout } from '@/components/layout/AppLayout'
import { AcceptInvitationPage } from '@/features/auth/AcceptInvitationPage'
import { ForgotPasswordPage } from '@/features/auth/ForgotPasswordPage'
import { LoginPage } from '@/features/auth/LoginPage'
import { ResetPasswordPage } from '@/features/auth/ResetPasswordPage'
import { SignUpPage } from '@/features/auth/SignUpPage'
import { AuditLogPage } from '@/features/audit/AuditLogPage'
import { DashboardPage } from '@/features/dashboard/DashboardPage'
import { MembersPage } from '@/features/members/MembersPage'
import { OnboardingPage } from '@/features/onboarding/OnboardingPage'
import { OnboardingTeamPage } from '@/features/onboarding/OnboardingTeamPage'
import { OrganizationPickerPage } from '@/features/onboarding/OrganizationPickerPage'
import { OrganizationSettingsPage } from '@/features/organization/OrganizationSettingsPage'
import { SettingsLayout } from '@/features/organization/SettingsLayout'
import { ComingSoonPage } from '@/features/placeholder/ComingSoonPage'
import { RolesPage } from '@/features/roles/RolesPage'
import { RequireAuth, RequireGuest, RequireOrganization, RequirePermission } from './guards'
import { navigation } from './navigation'
import { NotFoundPage } from './NotFoundPage'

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
                  { path: 'auditoria', element: <RequirePermission permission="audit_logs.read"><AuditLogPage /></RequirePermission> },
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
