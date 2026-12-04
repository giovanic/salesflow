# Catálogo único de permissões. Funções (roles) guardam subconjuntos destas chaves.
# Permissões de módulos futuros já existem aqui para que as funções padrão nasçam completas.
module Permissions
  CATALOG = {
    "organization" => {
      "organization.manage" => "Editar dados e configurações da organização"
    },
    "members" => {
      "members.read" => "Ver membros e convites",
      "members.manage" => "Convidar, alterar função, suspender e remover membros",
      "roles.manage" => "Criar e editar funções e permissões"
    },
    "teams" => {
      "teams.read" => "Ver equipes",
      "teams.manage" => "Criar e editar equipes e metas"
    },
    "crm" => {
      "companies.read" => "Ver empresas",
      "companies.manage" => "Criar e editar empresas",
      "contacts.read" => "Ver contatos",
      "contacts.manage" => "Criar e editar contatos",
      "leads.read" => "Ver os próprios leads",
      "leads.read_all" => "Ver leads de toda a organização",
      "leads.manage" => "Criar e editar leads",
      "leads.assign" => "Distribuir leads",
      "leads.import" => "Importar dados",
      "data.export" => "Exportar dados",
      "crm.configure" => "Configurar etapas do pipeline e tags"
    },
    "campaigns" => {
      "campaigns.read" => "Ver campanhas e cadências",
      "campaigns.manage" => "Criar e editar campanhas e cadências"
    },
    "inbox" => {
      "inbox.read" => "Ver conversas",
      "inbox.reply" => "Responder conversas"
    },
    "meetings" => {
      "meetings.read" => "Ver reuniões",
      "meetings.manage" => "Agendar e editar reuniões"
    },
    "analytics" => {
      "analytics.read" => "Ver os próprios indicadores",
      "analytics.read_team" => "Ver indicadores de equipes e da organização"
    },
    "integrations" => {
      "integrations.manage" => "Conectar e configurar integrações"
    },
    "ai" => {
      "ai.use" => "Usar o AI Copilot",
      "ai.insights" => "Usar insights gerenciais do AI Copilot"
    },
    "privacy" => {
      "privacy.manage" => "Gerir descadastramentos, supressão e solicitações de titulares (LGPD)"
    },
    "administration" => {
      "audit_logs.read" => "Ver log de auditoria",
      "billing.manage" => "Gerir plano e cobrança"
    }
  }.freeze

  ALL = CATALOG.values.flat_map(&:keys).freeze

  READ_ONLY = %w[
    members.read teams.read companies.read contacts.read leads.read leads.read_all
    campaigns.read inbox.read meetings.read analytics.read analytics.read_team
  ].freeze

  # Funções criadas em toda organização nova. A de proprietário sempre tem tudo.
  SYSTEM_ROLES = {
    "owner" => {
      name: "Proprietário",
      description: "Acesso total, inclusive cobrança e transferência de propriedade",
      permissions: ALL
    },
    "admin" => {
      name: "Administrador",
      description: "Administra a organização, exceto cobrança",
      permissions: ALL - %w[billing.manage]
    },
    "sales_manager" => {
      name: "Gestor comercial",
      description: "Gerencia equipes, campanhas, leads e indicadores",
      permissions: %w[
        members.read teams.read teams.manage
        companies.read companies.manage contacts.read contacts.manage
        leads.read leads.read_all leads.manage leads.assign leads.import data.export crm.configure
        campaigns.read campaigns.manage inbox.read inbox.reply meetings.read meetings.manage
        analytics.read analytics.read_team ai.use ai.insights privacy.manage
      ]
    },
    "sdr" => {
      name: "SDR / BDR",
      description: "Prospecta e qualifica os leads atribuídos",
      permissions: %w[
        members.read teams.read companies.read companies.manage contacts.read contacts.manage
        leads.read leads.manage campaigns.read inbox.read inbox.reply
        meetings.read meetings.manage analytics.read ai.use
      ]
    },
    "account_executive" => {
      name: "Executivo de contas",
      description: "Recebe reuniões e oportunidades qualificadas",
      permissions: %w[
        members.read teams.read companies.read contacts.read leads.read inbox.read
        meetings.read meetings.manage analytics.read ai.use
      ]
    },
    "viewer" => {
      name: "Leitor",
      description: "Somente leitura",
      permissions: READ_ONLY
    }
  }.freeze

  OWNER_ROLE_KEY = "owner".freeze

  def self.valid?(key) = ALL.include?(key)

  def self.catalog_for_api
    CATALOG.map do |group, perms|
      { group: group, permissions: perms.map { |key, label| { key: key, label: label } } }
    end
  end
end
