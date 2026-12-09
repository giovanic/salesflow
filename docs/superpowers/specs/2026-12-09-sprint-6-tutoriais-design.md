# Sprint 6 — Tutoriais por tela (design)

## Intenção

Quem chega numa tela nova do SalesFlow precisa entender para que ela serve e como usá-la sem pedir ajuda.
Pedido do usuário: "um tutorial em cada uma das telas, clicando em algum ícone", parecido com o modal
"Como medimos" (passos com bolinhas de progresso, um título por passo, cartões com ícone, texto de apoio,
Anterior · 1/8 · Próximo).

## Metas, não metas

- Meta: toda tela do app logado tem um tutorial de 3 a 6 passos, aberto por um botão "?" no topo.
- Não meta: tour guiado que destaca elementos na tela, abertura automática na primeira visita, conteúdo editável
  pelo cliente, vídeos, backend (nada é gravado).
- Fracasso: tutorial que descreve algo que a tela não faz, ou tela sem tutorial.

## Abordagens consideradas (escolha do Claude)

1. **Botão "?" no topo, que abre o tutorial da rota atual (escolhida).** Um lugar só, aparece em todas as telas
   do layout, inclusive as de detalhe e as de configuração; o conteúdo fica num arquivo de dados por rota.
2. Ícone no cabeçalho de cada página: exige mexer em ~27 páginas e nem todas usam `PageHeader`.
3. Tour com destaque de elementos (biblioteca externa): mais caro, frágil a mudanças de layout e fora do pedido.

## Design

- `frontend/src/features/tutorials/`:
  - `content.ts`: lista de tutoriais `{ path, title, steps[] }`, com `path` no formato das rotas (`/leads/:id`);
    passo `{ title, items?: [{ icon, text }], tags?: string[], text? }`. `findTutorial(pathname)` casa a rota.
  - `TutorialButton.tsx`: botão redondo com "?" (`aria-label="Como usar esta tela"`) no topo, ao lado do menu da
    conta; some se a rota não tiver tutorial.
  - `TutorialDialog.tsx`: usa o `Dialog` do sistema; título "Como usar: <tela>", bolinhas de progresso (a atual
    alongada, na cor da marca), título do passo, cartões com ícone, linha de tags em caixa alta, texto de apoio;
    rodapé "Anterior" (desativado no primeiro), "N/T" e "Próximo" ("Concluir" no último, que fecha). Setas ← →
    também navegam. Abrir de novo começa do primeiro passo.
- Visual no padrão do app (claro, `brand`), não o tema escuro da imagem: a imagem é referência de estrutura.
- Conteúdo em pt-BR, a partir das regras de negócio e das telas como estão (permissões citadas quando mudam o
  que a pessoa vê).
- Telas cobertas: dashboard, leads (lista/quadro e ficha), contatos e empresas (lista e ficha), importar e exportar
  (lista, nova importação, importação), equipe, reuniões, relatórios, caixa de entrada, campanhas (lista e
  detalhe), cadências (lista e editor), integrações, AI Copilot e as 7 páginas de configurações.

## Testes

- Vitest: o botão abre o tutorial da tela; navegação (Anterior desativado no início, contador, Concluir fecha,
  setas); reabrir volta ao passo 1; sem tutorial, sem botão; todo item de `navigation` e `settingsNavigation` e
  toda rota de detalhe tem tutorial.
- E2E: no fluxo do CRM, abrir o tutorial de Leads e percorrer até o fim (sem cadastro novo: a suíte está no
  limite de cadastros por IP).

## Documentação

ROADMAP: nova fase 6 (Tutoriais); Production Ready passa a ser a 7 (referências "Sprint 6" de produção nos docs
viram "Sprint 7"). README: uma linha sobre o "?".
