module Plans
  # Uso e limites do plano da organização ativa. O limite só barra o que é novo: nada que já existe some nem trava,
  # mesmo se a organização mudar para um plano menor. Responder uma conversa nunca é barrado.
  class Limits
    KEYS = %i[members leads campaigns messages integrations ai_credits].freeze
    MESSAGES = {
      members: "Seu plano permite até %s pessoas, contando os convites pendentes",
      leads: "Seu plano permite até %s leads",
      campaigns: "Seu plano permite até %s campanhas em andamento",
      integrations: "Seu plano permite até %s integrações"
    }.freeze
    SENT_STATUSES = %w[queued sending sent delivered read bounced].freeze

    def self.current = new(ActsAsTenant.current_tenant)

    def initialize(organization)
      @organization = organization
      @plan = organization.plan_details
    end

    attr_reader :plan

    def usage = KEYS.index_with { |key| public_send(key) }

    # Convite pendente conta: senão o time passaria do limite quando todos aceitassem.
    def members = Membership.active.count + Invitation.pending.count
    def leads = Lead.count
    def campaigns = Campaign.where(status: %w[running paused]).count
    def integrations = ChannelAccount.count

    # E-mails e WhatsApps do mês, enviados ou na fila, no fuso da organização.
    def messages
      Message.where(direction: "outbound", status: SENT_STATUSES, created_at: month_start..).count
    end

    def ai_credits
      (AiRequest.in_month(@organization, month_start.to_date).sum(:cost_micros) / AiRequest::MICROS_PER_CREDIT.to_f).round(2)
    end

    # Trava a linha da organização: dois convites (ou campanhas, ou integrações) ao mesmo tempo não passam do limite.
    # Chamar dentro de uma transação.
    def check!(key)
      max = plan.public_send(key)
      return if max.nil?

      @organization.lock!
      exceeded!(key, max) if public_send(key) >= max
    end

    # Numa importação a contagem é feita uma vez e depois somada (milhares de linhas no mesmo job). Dois cadastros
    # simultâneos podem passar do limite por um ou dois: aqui a trava custaria mais do que vale.
    def check_lead!
      return if plan.leads.nil?

      # Linha que falhou depois de contada infla a soma: antes de recusar, conta de novo.
      Current.leads_count = leads if Current.leads_count.nil? || Current.leads_count >= plan.leads
      exceeded!(:leads, plan.leads) if Current.leads_count >= plan.leads
      Current.leads_count += 1
    end

    # A cadência espera em vez de pular o passo (Cadences::RunEnrollment).
    def messages_exhausted? = plan.messages.present? && messages >= plan.messages

    private

    def month_start = Time.current.in_time_zone(@organization.timezone).beginning_of_month

    def exceeded!(key, max)
      number = ActiveSupport::NumberHelper.number_to_delimited(max, delimiter: ".")
      raise ApplicationError::BusinessRule.new(
        "#{format(MESSAGES.fetch(key), number)}. Fale com o time do SalesFlow para mudar de plano",
        code: "plan_limit_reached", details: { limit: key.to_s, max: max }
      )
    end
  end
end
