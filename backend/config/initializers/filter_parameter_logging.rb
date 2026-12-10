# Be sure to restart your server when you modify this file.

# Configure parameters to be partially matched (e.g. passw matches password) and filtered from the log file.
# Use this to limit dissemination of sensitive information.
# See the ActiveSupport::ParameterFilter documentation for supported notations and behaviors.
Rails.application.config.filter_parameters += [
  :passw, :email, :phone, :cpf, :cnpj, :document, :secret, :token, :_key, :crypt, :salt, :certificate, :otp, :ssn, :cvv, :cvc, :credentials,
  # AI Copilot: prompt, resultado e textos da pessoa carregam dados pessoais
  :prompt, :result, :instrucao, :instructions, :feedback_comment
]
