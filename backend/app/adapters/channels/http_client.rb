require "net/http"

module Channels
  # HTTP JSON com Net::HTTP. Falhas de rede e tempo esgotado viram Errors::Transient; a interpretação
  # do status HTTP fica com cada adaptador.
  module HttpClient
    Response = Data.define(:status, :json)

    NETWORK_ERRORS = [ Timeout::Error, Errno::ECONNREFUSED, Errno::ECONNRESET, Errno::EHOSTUNREACH, Errno::ETIMEDOUT,
                       SocketError, EOFError, OpenSSL::SSL::SSLError, Net::HTTPBadResponse ].freeze

    def self.request(method, url, body: nil, headers: {}, timeout: 15)
      uri = URI(url)
      request = Net::HTTP.const_get(method.to_s.capitalize).new(uri)
      headers.each { |key, value| request[key] = value }
      if body
        request["Content-Type"] = "application/json"
        request.body = JSON.generate(body)
      end
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
        open_timeout: timeout, read_timeout: timeout, write_timeout: timeout) { |http| http.request(request) }
      Response.new(status: response.code.to_i, json: parse(response.body))
    rescue *NETWORK_ERRORS => e
      message = e.is_a?(Timeout::Error) ? "Tempo esgotado ao falar com o provedor" : "Falha de conexão: #{e.message}"
      raise Errors::Transient, message
    end

    def self.parse(body)
      body.present? ? JSON.parse(body) : {}
    rescue JSON::ParserError
      { "raw" => body.to_s.truncate(500) }
    end
  end
end
