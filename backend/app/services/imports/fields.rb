module Imports
  # Campos que cada tipo de importação aceita e os cabeçalhos reconhecidos automaticamente
  # (comparados sem acento, caixa ou pontuação).
  module Fields
    COMPANY = {
      "name" => [ "Nome da empresa", %w[empresa nome nome_da_empresa nome_fantasia company company_name conta account] ],
      "legal_name" => [ "Razão social", %w[razao_social legal_name] ],
      "document" => [ "CNPJ", %w[cnpj documento document] ],
      "domain" => [ "Domínio", %w[dominio domain dominio_do_site] ],
      "website" => [ "Site", %w[site website url pagina] ],
      "phone" => [ "Telefone da empresa", %w[telefone_da_empresa telefone_empresa company_phone] ],
      "segment" => [ "Segmento", %w[segmento setor industria industry segment ramo] ],
      "size" => [ "Porte (funcionários)", %w[porte tamanho funcionarios size employees] ],
      "city" => [ "Cidade", %w[cidade city municipio] ],
      "state" => [ "UF", %w[uf estado state] ],
      "linkedin_url" => [ "LinkedIn da empresa", %w[linkedin_da_empresa linkedin_empresa company_linkedin] ],
      "description" => [ "Descrição", %w[descricao description observacoes_da_empresa] ]
    }.freeze

    CONTACT = {
      "name" => [ "Nome do contato", %w[nome nome_do_contato contato name full_name nome_completo pessoa] ],
      "email" => [ "E-mail", %w[email e_mail email_do_contato mail] ],
      "phone" => [ "Telefone", %w[telefone celular whatsapp phone mobile fone] ],
      "job_title" => [ "Cargo", %w[cargo funcao job_title title posicao] ],
      "linkedin_url" => [ "LinkedIn", %w[linkedin linkedin_url perfil_linkedin] ],
      "notes" => [ "Observações", %w[observacoes obs notas notes] ]
    }.freeze

    LEAD = {
      "estimated_value" => [ "Valor estimado", %w[valor valor_estimado estimated_value ticket] ],
      "lead_notes" => [ "Observações do lead", %w[observacoes_do_lead notas_do_lead] ],
      "owner_email" => [ "E-mail do responsável", %w[responsavel email_do_responsavel sdr owner owner_email] ]
    }.freeze

    TAGS = { "tags" => [ "Tags", %w[tags tag etiquetas marcadores] ] }.freeze

    def self.prefixed(fields, prefix, label)
      fields.to_h do |key, (name, synonyms)|
        [ "#{prefix}_#{key}", [ "#{name} (#{label})", synonyms.map { "#{prefix}_#{_1}" } + synonyms ] ]
      end
    end

    CATALOG = {
      "companies" => COMPANY.merge(TAGS),
      "contacts" => CONTACT.merge(prefixed(COMPANY.slice("name", "document", "domain", "website"), "company", "empresa"))
        .merge(TAGS),
      "leads" => prefixed(CONTACT.except("notes"), "contact", "contato")
        .merge(prefixed(COMPANY.except("description", "legal_name"), "company", "empresa"))
        .merge(LEAD).merge(TAGS)
    }.freeze

    # Pelo menos um destes campos precisa estar mapeado.
    REQUIRED = {
      "companies" => [ %w[name] ],
      "contacts" => [ %w[name] ],
      "leads" => [ %w[contact_name company_name] ]
    }.freeze

    def self.for(kind) = CATALOG.fetch(kind)

    def self.for_api(kind)
      self.for(kind).map { |key, (label, _)| { key: key, label: label } }
    end

    def self.normalize(text) = I18n.transliterate(text.to_s).downcase.gsub(/[^a-z0-9]+/, "_").gsub(/\A_+|_+\z/, "")

    # Sugere o campo de cada coluna pelo cabeçalho; cada campo é usado uma vez só.
    def self.suggest(kind, headers)
      used = Set.new
      headers.map do |header|
        key = normalize(header)
        field = self.for(kind).find { |name, (_, synonyms)| !used.include?(name) && (name == key || synonyms.include?(key)) }&.first
        used << field if field
        field
      end
    end

    def self.missing_required(kind, mapping)
      REQUIRED.fetch(kind).reject { |alternatives| (alternatives & mapping.compact).any? }
    end
  end
end
