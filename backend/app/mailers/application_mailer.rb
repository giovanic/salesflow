# E-mails transacionais da plataforma (conta, convites). Prospecção usa outro canal (Sprint 4).
# O visual fica no layout `mailer` e nas parciais de `shared/mailer`: estilos inline e tabelas, porque Outlook e Gmail
# ignoram boa parte do CSS.
class ApplicationMailer < ActionMailer::Base
  # `frontend/public/favicon.svg` em PNG (108 px, mostrado em 36): os leitores de e-mail não exibem SVG.
  LOGO = Rails.root.join("app/assets/images/email-logo.png")

  default from: -> { Rails.configuration.x.mail_from }
  layout "mailer"
  helper_method :app_url
  # Dentro do e-mail, e não por link: aparece mesmo em quem bloqueia imagens externas.
  before_action { attachments.inline["logo.png"] = LOGO.binread }

  private

  def app_url(path = "") = "#{Rails.configuration.x.app_url}#{path}"
end
