# Passo de uma cadência. `wait_minutes` conta desde o passo anterior (o primeiro, desde a inscrição).
#   email: assunto (ou resposta na mesma thread) e corpo com variáveis;
#   whatsapp: modelo aprovado e parâmetros (a empresa inicia a conversa);
#   call/task: instruções; viram tarefa do dono do lead.
class CadenceStep < ApplicationRecord
  KINDS = %w[email whatsapp call task].freeze
  MESSAGE_KINDS = %w[email whatsapp].freeze

  acts_as_tenant :organization

  belongs_to :cadence, inverse_of: :steps

  normalizes :subject, :template_name, :template_language, with: CrmNormalization::TEXT
  normalizes :body, with: ->(text) { text.to_s.strip.presence }

  validates :kind, inclusion: { in: KINDS }
  validates :position, numericality: { only_integer: true, greater_than: 0 }
  validates :wait_minutes, numericality: { only_integer: true, in: 0..86_400 }
  validates :subject, length: { maximum: 200 }
  validates :body, length: { maximum: 20_000 }
  validates :body, presence: true, if: -> { kind == "email" }
  validates :subject, presence: true, if: -> { kind.in?(%w[email task]) && !reply_in_thread }
  validates :template_name, presence: true, if: -> { kind == "whatsapp" }
  validate :known_variables

  def message? = MESSAGE_KINDS.include?(kind)
  def channel = kind

  private

  def known_variables
    texts = [ subject, body, *Array(template_params) ].compact
    unknown = texts.flat_map { |text| Cadences::Template.unknown_variables(text.to_s) }.uniq
    return if unknown.empty?

    errors.add(:base, "Passo #{position}: variável desconhecida #{unknown.map { |name| "{{#{name}}}" }.join(', ')}")
  end
end
