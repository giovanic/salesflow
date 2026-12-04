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
        render_data(LeadSerializer.many(records), meta: meta)
      end

      def show
        lead = find_record
        authorize lead
        render_data(LeadSerializer.one(lead))
      end

      def create
        authorize Lead
        lead = Crm::SaveLead.call(actor: Current.membership, lead: Lead.new, attributes: lead_params)
        render_data(LeadSerializer.one(lead), status: :created)
      end

      def update
        lead = find_record
        authorize lead
        Crm::SaveLead.call(actor: Current.membership, lead: lead, attributes: lead_params)
        render_data(LeadSerializer.one(lead.reload))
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
        params.permit(*Crm::SaveLead::ATTRIBUTES, :owner_id, tags: [],
          contact: Crm::SaveContact::ATTRIBUTES - [ :company_id ], company: Crm::SaveCompany::ATTRIBUTES)
      end
    end
  end
end
