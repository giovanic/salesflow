module Api
  module V1
    class ContactsController < ApplicationController
      include RecordHistory

      before_action :require_organization!

      def index
        authorize Contact
        scope = Crm::ContactsQuery.call(policy_scope(Contact), params).includes(:company, :tags)
        records, meta = paginate(scope)
        render_data(ContactSerializer.many(records, **counts(records.map(&:id))), meta: meta)
      end

      def show
        contact = find_record
        authorize contact
        render_data(ContactSerializer.one(contact, detail: true, **counts([ contact.id ])))
      end

      def create
        authorize Contact
        contact = Crm::SaveContact.call(record: Contact.new, attributes: contact_params)
        render_data(ContactSerializer.one(contact), status: :created)
      end

      def update
        contact = find_record
        authorize contact
        Crm::SaveContact.call(record: contact, attributes: contact_params)
        render_data(ContactSerializer.one(contact.reload, detail: true, **counts([ contact.id ])))
      end

      def destroy
        contact = find_record
        authorize contact
        Crm::DestroyRecord.call(record: contact)
        head :no_content
      end

      private

      def find_record = policy_scope(Contact).includes(:company, :tags).find(params[:id])

      def contact_params = params.permit(*Crm::SaveContact::ATTRIBUTES, tags: [])

      def counts(ids) = { leads_count: policy_scope(Lead).where(contact_id: ids).group(:contact_id).count }
    end
  end
end
