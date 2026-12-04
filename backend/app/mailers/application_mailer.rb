# E-mails transacionais da plataforma (conta, convites). Prospecção usa outro canal (Sprint 4).
class ApplicationMailer < ActionMailer::Base
  default from: -> { Rails.configuration.x.mail_from }
  layout "mailer"

  private

  def app_url(path) = "#{Rails.configuration.x.app_url}#{path}"
end
