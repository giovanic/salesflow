module Api
  module V1
    class CompaniesController < ApplicationController
      include RecordHistory

      before_action :require_organization!

      def index
        authorize Company
        scope = Crm::CompaniesQuery.call(policy_scope(Company), params).includes(:tags)
        records, meta = paginate(scope)
        render_data(CompanySerializer.many(records, **counts(records.map(&:id))), meta: meta)
      end

      def show
        company = find_record
        authorize company
        render_data(CompanySerializer.one(company, **counts([ company.id ])))
      end

      def create
        authorize Company
        company = Crm::SaveCompany.call(record: Company.new, attributes: company_params)
        render_data(CompanySerializer.one(company), status: :created)
      end

      def update
        company = find_record
        authorize company
        Crm::SaveCompany.call(record: company, attributes: company_params)
        render_data(CompanySerializer.one(company.reload, **counts([ company.id ])))
      end

      def destroy
        company = find_record
        authorize company
        Crm::DestroyRecord.call(record: company)
        head :no_content
      end

      private

      def find_record = policy_scope(Company).includes(:tags).find(params[:id])

      def company_params
        params.permit(*Crm::SaveCompany::ATTRIBUTES, tags: [])
      end

      def counts(ids)
        {
          contacts_count: policy_scope(Contact).where(company_id: ids).group(:company_id).count,
          leads_count: policy_scope(Lead).where(company_id: ids).group(:company_id).count
        }
      end
    end
  end
end
