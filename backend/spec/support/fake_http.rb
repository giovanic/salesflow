require "socket"

# Servidor HTTP mínimo para testar os adaptadores com Net::HTTP de verdade, sem rede externa.
# Uso:
#   server = FakeHttp.start { |request| [200, { "id" => "1" }] }
#   server.url  # => "http://127.0.0.1:PORTA"
#   server.requests.last  # => { method:, path:, headers:, body: }
#   server.stop
class FakeHttp
  Request = Data.define(:method, :path, :headers, :body) do
    def json = JSON.parse(body)
  end

  attr_reader :requests, :url

  def self.start(&handler) = new(&handler).tap(&:start)

  def initialize(&handler)
    @handler = handler
    @requests = []
    @server = TCPServer.new("127.0.0.1", 0)
    @url = "http://127.0.0.1:#{@server.addr[1]}"
  end

  def start
    @thread = Thread.new do
      loop do
        client = @server.accept
        handle(client)
      rescue IOError, Errno::EBADF
        break
      end
    end
  end

  def stop
    @server.close
    @thread&.join(1)
  end

  private

  def handle(client)
    request_line = client.gets.to_s
    method, path, = request_line.split
    headers = {}
    while (line = client.gets) && line != "\r\n"
      key, value = line.split(":", 2)
      headers[key.downcase] = value.to_s.strip
    end
    body = client.read(headers["content-length"].to_i).to_s
    request = Request.new(method: method, path: path, headers: headers, body: body)
    @requests << request

    status, payload, delay = @handler.call(request)
    sleep(delay) if delay
    text = payload.is_a?(String) ? payload : JSON.generate(payload || {})
    client.write("HTTP/1.1 #{status} X\r\nContent-Type: application/json\r\nContent-Length: #{text.bytesize}\r\n" \
                 "Connection: close\r\n\r\n#{text}")
  rescue Errno::EPIPE, Errno::ECONNRESET
    nil
  ensure
    client.close
  end
end
