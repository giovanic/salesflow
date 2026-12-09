# Sprint 6 — Tutoriais por tela: plano

**Goal:** botão "?" no topo que abre, em toda tela do app logado, um tutorial em passos.
**Spec:** `docs/superpowers/specs/2026-12-09-sprint-6-tutoriais-design.md`
**Stack:** React 19, Tailwind, lucide-react, Vitest, Playwright. Sem backend.

## Global Constraints

- Componentes só de `@/components/ui` (Dialog, Button); nada de CSS próprio além de classes Tailwind.
- Textos em pt-BR, fiéis ao que cada tela faz hoje.
- Sem cadastro novo no E2E (limite de 10 cadastros por hora por IP já atingido pela suíte).

### Task 1: Componentes e conteúdo

- Criar `features/tutorials/{content.ts,TutorialButton.tsx,TutorialDialog.tsx,tutorials.test.tsx}`; botão no
  `AppLayout`.
- Interfaces: `type TutorialStep = { title: string; items?: { icon: LucideIcon; text: string }[]; tags?: string[]; text?: string }`;
  `type Tutorial = { path: string; title: string; steps: TutorialStep[] }`; `findTutorial(pathname: string): Tutorial | undefined`.
- Testes primeiro (devem falhar): abre pelo "?" com "Como usar: Leads" e "1/N"; "Anterior" desativado no 1;
  "Próximo" avança; ArrowRight/ArrowLeft navegam; último mostra "Concluir" e fecha; reabrir volta ao 1; rota sem
  tutorial sem botão; cobertura de rotas (navigation, settingsNavigation e detalhes).
- Commit: `Sprint 6: tutoriais por tela`.

### Task 2: E2E e documentação

- `e2e/crm.spec.ts`: na lista de leads, abre o tutorial e percorre até "Concluir".
- ROADMAP (fase 6 nova, Production Ready → 7), referências "Sprint 6" de produção → "Sprint 7", README.
- Suíte: lint, typecheck, vitest, playwright.
- Commit: `Sprint 6: E2E e documentação dos tutoriais`.
