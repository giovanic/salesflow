module Api
  module V1
    class MeetingsController < ApplicationController
      INCLUDES = [ { lead: %i[contact company] }, :booked_by, :assigned_to ].freeze

      before_action :require_organization!

      def index
        authorize Meeting
        scope = MeetingsQuery.call(policy_scope(Meeting), params).includes(*INCLUDES)
        records, meta = paginate(scope)
        render_data(MeetingSerializer.many(records, policy_context: pundit_user), meta: meta)
      end

      def show
        meeting = find_meeting
        authorize meeting
        render_data(serialize(meeting))
      end

      # O lead precisa estar entre os que a pessoa vê (senão 404).
      def create
        authorize Meeting
        lead = policy_scope(Lead).find(params.require(:lead_id))
        meeting = Meetings::Save.call(meeting: Meeting.new(lead: lead), attributes: meeting_params)
        render_data(serialize(meeting), status: :created)
      end

      def update
        meeting = find_meeting
        authorize meeting
        Meetings::Save.call(meeting: meeting, attributes: meeting_params)
        render_data(serialize(meeting.reload))
      end

      def status
        meeting = find_meeting
        authorize meeting, :status?
        Meetings::ChangeStatus.call(meeting: meeting, status: params.require(:status), outcome: params[:outcome],
          canceled_reason: params[:canceled_reason])
        render_data(serialize(meeting.reload))
      end

      private

      def find_meeting = policy_scope(Meeting).includes(*INCLUDES).find(params[:id])

      def meeting_params = params.permit(*Meetings::Save::ATTRIBUTES)

      def serialize(meeting) = MeetingSerializer.one(meeting, policy_context: pundit_user)
    end
  end
end
