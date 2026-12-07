# Modelos do WhatsApp: leem quem monta cadências ou responde conversas.
class WhatsappTemplatePolicy < ApplicationPolicy
  def index? = can?("campaigns.manage") || can?("inbox.reply")
end
