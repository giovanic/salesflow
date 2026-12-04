class IdentityMailer < ApplicationMailer
  def password_reset(user)
    @user = user
    @url = app_url("/redefinir-senha?token=#{CGI.escape(user.password_reset_token)}")
    mail to: user.email, subject: "Redefinição de senha do SalesFlow"
  end
end
