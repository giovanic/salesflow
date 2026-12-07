module Api
  module V1
    class LeadsController < ApplicationController
      include RecordHistory

      INCLUDES = %i[contact company pipeline_stage owner tags].freeze

      before_action :require_organization!

      def index
        authorize Lead
        scope = Crm::LeadsQuery.call(policy_scope(Lead), params, user: Current.user).includes(*INCLUDES)
        records, meta = paginate(scope)
        render_data(LeadSerializer.many(records, policy_context: pundit_user), meta: meta)
      end

      def show
        lead = find_record
        authorize lead
        render_data(LeadSerializer.one(lead, policy_context: pundit_user))
      end

      def create
        authorize Lead
        service = Crm::SaveLead.new(actor: Current.membership, lead: Lead.new, attributes: lead_params)
        lead = service.call
        meta = { auto_assign: service.auto_assign_result } if service.auto_assign_result
        render_data(LeadSerializer.one(lead, policy_context: pundit_user), status: :created, meta: meta)
      end

      def update
        lead = find_record
        authorize lead
        Crm::SaveLead.call(actor: Current.membership, lead: lead, attributes: lead_params)
        render_data(LeadSerializer.one(lead.reload, policy_context: pundit_user))
      end

      # POST /leads/assignments — distribuição em lote (a uma pessoa ou repartida numa equipe).
      def assign
        authorize Lead
        leads = policy_scope(Lead, policy_scope_class: LeadPolicy::EditableScope)
        result = Distribution::BulkAssign.call(leads: leads, lead_ids: params.require(:lead_ids),
          owner_id: params[:owner_id], team_id: params[:team_id])
        render_data(result)
      end

      def destroy
        lead = find_record
        authorize lead
        Crm::DestroyRecord.call(record: lead)
        head :no_content
      end

      private

      def find_record = policy_scope(Lead).includes(*INCLUDES).find(params[:id])

      def lead_params
        params.permit(*Crm::SaveLead::ATTRIBUTES, :owner_id, :auto_assign, tags: [],
          contact: Crm::SaveContact::ATTRIBUTES - [ :company_id ], company: Crm::SaveCompany::ATTRIBUTES)
      end
    end
  end
end
