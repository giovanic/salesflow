module Messaging
  # Aplica um status de entrega informado pelo provedor (webhook ou simulação). Eventos chegam fora de
  # ordem: o status só avança (sent → delivered → read); falha só vale antes de entregue.
  class ApplyStatus < ApplicationService
    def initialize(message:, status:, at: Time.current, error_code: nil, error_message: nil)
      @message = message
      @status = status.to_s
      @at = at
      @error_code = error_code
      @error_message = error_message
    end

    def call
      @message.with_lock do
        @status == "failed" ? apply_failure : apply_progress
      end
      @message
    end

    private

    def apply_progress
      rank = Message::STATUS_RANK[@status]
      return if rank.nil?

      attributes = {}
      attributes[:delivered_at] = @message.delivered_at || @at if rank >= Message::STATUS_RANK["delivered"]
      attributes[:read_at] = @message.read_at || @at if @status == "read"
      current = Message::STATUS_RANK[@message.status]
      attributes[:status] = @status if current && rank > current
      @message.update!(attributes) if attributes.any?
    end

    def apply_failure
      return if Message::STATUS_RANK.fetch(@message.status, 0) >= Message::STATUS_RANK["delivered"]
      return if @message.status.in?(%w[failed canceled bounced])

      @message.update!(status: "failed", error_code: @error_code, error_message: @error_message.to_s.truncate(500).presence)
    end
  end
end
