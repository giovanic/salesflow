# Formato único de erro: { "error": { "code", "message", "details" } }.
module ErrorHandling
  extend ActiveSupport::Concern

  included do
    rescue_from StandardError, with: :render_internal_error unless Rails.env.local?
    rescue_from ApplicationError, with: :render_application_error
    rescue_from ActiveRecord::RecordNotFound, with: :render_not_found
    rescue_from ActiveRecord::RecordInvalid, with: :render_record_invalid
    rescue_from ActiveRecord::RecordNotDestroyed, with: :render_record_invalid
    rescue_from ActionController::ParameterMissing, with: :render_bad_request
    rescue_from Pundit::NotAuthorizedError, with: :render_forbidden
  end

  private

  def render_error(status:, code:, message:, details: nil)
    render json: { error: { code: code, message: message, details: details }.compact }, status: status
  end

  def render_application_error(error)
    render_error(status: error.status, code: error.code, message: error.message, details: error.details)
  end

  def render_not_found(_error = nil)
    render_error(status: :not_found, code: "not_found", message: "Recurso não encontrado")
  end

  def render_record_invalid(error)
    record = error.record
    render_error(
      status: :unprocessable_content, code: "validation_failed",
      message: record.errors.full_messages.to_sentence.presence || "Dados inválidos",
      details: record.errors.to_hash
    )
  end

  def render_bad_request(error)
    render_error(status: :bad_request, code: "bad_request", message: error.message)
  end

  def render_forbidden(_error = nil)
    render_error(status: :forbidden, code: "forbidden", message: ApplicationError::Forbidden::MESSAGE)
  end

  def render_rate_limited
    render_error(status: :too_many_requests, code: "rate_limited",
      message: "Muitas tentativas. Aguarde alguns minutos e tente de novo.")
  end

  def render_internal_error(error)
    Rails.error.report(error, handled: true)
    render_error(status: :internal_server_error, code: "internal_error",
      message: "Erro inesperado. Informe o código #{request.request_id} ao suporte.")
  end
end
