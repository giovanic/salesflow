module Privacy
  # Gera os arquivos do relatório de acesso (HTML e JSON), que valem por 7 dias; a retenção diária os apaga.
  class AccessReportJob < TenantJob
    queue_as :default

    def perform(_organization_id, request_id, actor_id = nil)
      request = PrivacyRequest.find_by(id: request_id)
      return if request.nil? || !request.identity_verified? || request.contact_ids.empty?

      report = AccessReport.call(request)
      basename = "relatorio-de-acesso-#{request.id.first(8)}"
      request.report_html.attach(io: StringIO.new(report[:html]), filename: "#{basename}.html", content_type: "text/html")
      request.report_json.attach(io: StringIO.new(report[:json]), filename: "#{basename}.json", content_type: "application/json")
      request.update!(report_expires_at: PrivacyRequest::REPORT_TTL.from_now)
      Current.set(user: User.find_by(id: actor_id)) { SaveRequest.audit(request, "report_generated") }
    end
  end
end
