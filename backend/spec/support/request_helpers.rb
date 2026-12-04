module RequestHelpers
  PASSWORD = "senha-segura-123".freeze

  def json = response.parsed_body
  def data = json["data"]
  def error_code = json.dig("error", "code")

  def sign_in(user, password: PASSWORD)
    post "/api/v1/auth/sign_in", params: { email: user.email, password: password }, as: :json
    expect(response).to have_http_status(:ok), "login falhou: #{response.body}"
  end

  def switch_to(organization)
    put "/api/v1/session", params: { organization_id: organization.id }, as: :json
  end

  # Login já com a organização ativa.
  def sign_in_to(organization, user)
    sign_in(user)
    switch_to(organization)
    expect(response).to have_http_status(:ok), "troca de organização falhou: #{response.body}"
  end
end
