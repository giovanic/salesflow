require "rails_helper"
require "open3"

# Em desenvolvimento nada carrega a gem `mail` nem `net/smtp` antes do primeiro envio (nos testes o
# ActionMailer já vem carregado). Num processo novo, o adaptador sandbox e o montador de e-mail precisam
# carregar o que usam: senão o envio falha com NameError e o `rescue Net::...` mascara o erro.
RSpec.describe "Carga das dependências do envio de e-mail" do
  it "o sandbox e o EmailBuilder resolvem Mail e Net::SMTP sozinhos, num processo novo" do
    script = <<~RUBY
      Channels::Sandbox
      Messaging::EmailBuilder
      Messaging::RecordInbound
      puts [defined?(Mail::Part), defined?(Mail::Address), defined?(Net::SMTPFatalError)].inspect
    RUBY
    env = { "RAILS_ENV" => "development", "DISABLE_SPRING" => "1" }
    output, status = Open3.capture2e(env, "bin/rails", "runner", script, chdir: Rails.root.to_s)

    expect(status).to be_success, output
    expect(output.lines.last.strip).to eq('["constant", "constant", "constant"]')
  end
end
