# Payloads no formato do webhook da WhatsApp Cloud API (field "messages").
module WhatsappPayloads
  def whatsapp_payload(statuses: [], messages: [], phone_number_id: "1098765")
    value = { "messaging_product" => "whatsapp",
              "metadata" => { "display_phone_number" => "551140000000", "phone_number_id" => phone_number_id } }
    value["statuses"] = statuses if statuses.any?
    if messages.any?
      value["messages"] = messages
      value["contacts"] = messages.map { |m| { "profile" => { "name" => "Contato" }, "wa_id" => m["from"] } }
    end
    { "object" => "whatsapp_business_account",
      "entry" => [ { "id" => "2098765", "changes" => [ { "value" => value, "field" => "messages" } ] } ] }
  end

  def whatsapp_status(wamid, status, errors: nil)
    { "id" => wamid, "status" => status, "timestamp" => Time.current.to_i.to_s, "recipient_id" => "5511988887777",
      "errors" => errors }.compact
  end

  def whatsapp_text(wamid, body, from: "5511988887777")
    { "from" => from, "id" => wamid, "timestamp" => Time.current.to_i.to_s, "type" => "text", "text" => { "body" => body } }
  end

  def whatsapp_signature(body, secret = "segredo-do-app")
    "sha256=#{OpenSSL::HMAC.hexdigest('SHA256', secret, body)}"
  end
end

RSpec.configure { |config| config.include WhatsappPayloads }
