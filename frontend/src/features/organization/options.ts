// Espelham as listas validadas no backend (Organization::SEGMENTS / COMPANY_SIZES).
export const segmentOptions = [
  { value: 'software', label: 'Software e SaaS' },
  { value: 'servicos', label: 'Serviços B2B' },
  { value: 'industria', label: 'Indústria' },
  { value: 'varejo', label: 'Varejo e distribuição' },
  { value: 'saude', label: 'Saúde' },
  { value: 'educacao', label: 'Educação' },
  { value: 'financeiro', label: 'Serviços financeiros' },
  { value: 'agencia', label: 'Agência de marketing/vendas' },
  { value: 'consultoria', label: 'Consultoria comercial' },
  { value: 'outro', label: 'Outro' },
]

export const companySizeOptions = ['1-10', '11-50', '51-200', '201-500', '500+'].map((value) => ({
  value,
  label: `${value} pessoas`,
}))

export const timezoneOptions = [
  { value: 'America/Sao_Paulo', label: 'Brasília (GMT-3)' },
  { value: 'America/Manaus', label: 'Manaus (GMT-4)' },
  { value: 'America/Cuiaba', label: 'Cuiabá (GMT-4)' },
  { value: 'America/Rio_Branco', label: 'Rio Branco (GMT-5)' },
  { value: 'America/Noronha', label: 'Fernando de Noronha (GMT-2)' },
]
