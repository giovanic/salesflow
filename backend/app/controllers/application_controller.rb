class ApplicationController < ActionController::API
  include ActionController::Cookies
  include Pundit::Authorization
  include ErrorHandling
  include Authentication
  include TenantContext
  include Pagination

  wrap_parameters false
  prepend_before_action :set_request_context
  # Policies obrigatórias: toda ação precisa chamar `authorize` (ou pular de forma explícita).
  after_action :verify_authorized

  private

  def set_request_context
    Current.request_id = request.request_id
    Current.ip_address = request.remote_ip
    Current.user_agent = request.user_agent
  end

  def render_data(data, status: :ok, meta: nil)
    render json: { data: data, meta: meta }.compact, status: status
  end
end
