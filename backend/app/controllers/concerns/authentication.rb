# Sessão por cookie httpOnly assinado. O id da sessão aponta para uma linha em `sessions`,
# que pode ser revogada no servidor (logout, troca de senha).
module Authentication
  extend ActiveSupport::Concern

  COOKIE_NAME = :sf_session

  included do
    before_action :require_authentication
  end

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :require_authentication, **options
      prepend_before_action :resume_session, **options
    end
  end

  private

  def require_authentication
    resume_session || raise(ApplicationError::Unauthenticated)
  end

  def resume_session
    Current.session ||= find_session_by_cookie
    return unless Current.session

    Current.session.touch_activity!
    Current.user = Current.session.user
  end

  def find_session_by_cookie
    id = cookies.signed[COOKIE_NAME]
    return unless id

    Session.active.includes(:user).find_by(id: id)
  end

  def start_session_for(user, organization: nil)
    organization ||= user.memberships_across_organizations.first&.organization
    session = user.sessions.create!(
      current_organization: organization,
      ip_address: request.remote_ip,
      user_agent: request.user_agent.to_s.first(255)
    )
    user.update_column(:last_sign_in_at, Time.current)
    cookies.signed[COOKIE_NAME] = {
      value: session.id, httponly: true, same_site: :lax,
      secure: Rails.env.production? || Rails.env.staging?, expires: session.expires_at
    }
    Current.session = session
    Current.user = user
  end

  def terminate_session
    Current.session&.destroy
    cookies.delete(COOKIE_NAME)
  end
end
