module Exports
  # Colunas do CSV exportado por recurso: [cabeçalho, valor].
  module Columns
    LEGAL_BASES = {
      "legitimate_interest" => "Legítimo interesse", "consent" => "Consentimento",
      "contract" => "Execução de contrato", "legal_obligation" => "Obrigação legal"
    }.freeze
    STATUSES = { "open" => "Em andamento", "won" => "Convertido", "lost" => "Descartado" }.freeze

    def self.tags(record) = record.tags.map(&:name).join(", ")
    def self.time(value) = value&.in_time_zone&.strftime("%d/%m/%Y %H:%M")

    DEFINITIONS = {
      "companies" => {
        includes: [ :tags ],
        columns: [
          [ "Nome", :name ], [ "Razão social", :legal_name ], [ "CNPJ", :document ], [ "Domínio", :domain ],
          [ "Site", :website ], [ "Telefone", :phone ], [ "Segmento", :segment ], [ "Porte", :size ],
          [ "Cidade", :city ], [ "UF", :state ], [ "LinkedIn", :linkedin_url ], [ "Origem", :source ],
          [ "Tags", ->(r) { tags(r) } ], [ "Criada em", ->(r) { time(r.created_at) } ]
        ]
      },
      "contacts" => {
        includes: [ :company, :tags ],
        columns: [
          [ "Nome", :name ], [ "E-mail", :email ], [ "Telefone", :phone ], [ "Cargo", :job_title ],
          [ "Empresa", ->(r) { r.company&.name } ], [ "LinkedIn", :linkedin_url ], [ "Origem", :source ],
          [ "Base legal (LGPD)", ->(r) { LEGAL_BASES[r.legal_basis] } ], [ "Tags", ->(r) { tags(r) } ],
          [ "Criado em", ->(r) { time(r.created_at) } ]
        ]
      },
      "leads" => {
        includes: [ :contact, :company, :pipeline_stage, :owner, :tags ],
        columns: [
          [ "Contato", ->(r) { r.contact&.name } ], [ "E-mail", ->(r) { r.contact&.email } ],
          [ "Telefone", ->(r) { r.contact&.phone } ], [ "Empresa", ->(r) { r.company&.name } ],
          [ "Etapa", ->(r) { r.pipeline_stage.name } ], [ "Situação", ->(r) { STATUSES[r.status] } ],
          [ "Responsável", ->(r) { r.owner&.name } ], [ "Origem", :source ],
          [ "Valor estimado", ->(r) { r.estimated_value&.to_s("F")&.tr(".", ",") } ],
          [ "Motivo do descarte", :lost_reason ], [ "Tags", ->(r) { tags(r) } ],
          [ "Última atividade", ->(r) { time(r.last_activity_at) } ], [ "Criado em", ->(r) { time(r.created_at) } ]
        ]
      }
    }.freeze

    def self.for(resource) = DEFINITIONS.fetch(resource)
  end
end
