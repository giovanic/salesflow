# Conta de um canal de comunicação da organização: caixa de e-mail (SMTP + IMAP), número do WhatsApp
# Business (Cloud API) ou o provedor simulado (sandbox). Pode pertencer a uma pessoa (caixa pessoal do SDR).
# Credenciais ficam criptografadas e nunca saem pela API.
class ChannelAccount < ApplicationRecord
  CHANNELS = %w[email whatsapp].freeze
  PROVIDERS = { "email" => %w[smtp_imap sandbox], "whatsapp" => %w[whatsapp_cloud sandbox] }.freeze
  STATUSES = %w[active error disabled].freeze

  acts_as_tenant :organization

  belongs_to :user, optional: true
  # Excluir a conta mantém o histórico (as mensagens ficam sem conta).
  has_many :conversations, dependent: :nullify
  has_many :messages, dependent: :nullify

  encrypts :credentials
  serialize :credentials, coder: JSON

  normalizes :name, with: CrmNormalization::TEXT

  validates :channel, inclusion: { in: CHANNELS }
  validates :provider, inclusion: { in: ->(account) { PROVIDERS.fetch(account.channel, []) } }
  validates :status, inclusion: { in: STATUSES }
  validates :name, presence: true, length: { maximum: 120 }
  validates :daily_limit, numericality: { only_integer: true, in: 1..10_000 }
  validates :user_id, uniqueness: { scope: %i[organization_id channel] }, allow_nil: true
  validate :user_is_active_member, if: -> { user_id.present? && will_save_change_to_user_id? }

  before_validation :generate_tokens, on: :create
  before_save :unset_other_defaults, if: -> { default? && will_save_change_to_default? }

  scope :active, -> { where(status: "active") }
  scope :email, -> { where(channel: "email") }
  scope :whatsapp, -> { where(channel: "whatsapp") }

  # Conta que envia por uma pessoa: a caixa ativa dela no canal; senão, a padrão ativa da organização.
  def self.sender_for(channel:, user:)
    accounts = active.where(channel: channel)
    (user && accounts.find_by(user_id: user.id)) || accounts.find_by(default: true)
  end

  def credentials = super || {}
  def adapter = Channels::Registry.for(self)
  def sandbox? = provider == "sandbox"
  def active? = status == "active"
  def setting(key) = settings.to_h[key.to_s]

  def webhook_url
    return unless provider == "whatsapp_cloud"

    "#{Rails.configuration.x.api_url}/webhooks/whatsapp/#{webhook_token}"
  end

  private

  def generate_tokens
    self.webhook_token ||= SecureRandom.urlsafe_base64(24)
    self.verify_token ||= SecureRandom.hex(16)
  end

  def unset_other_defaults
    self.class.where(channel: channel, default: true).where.not(id: id).update_all(default: false)
  end

  def user_is_active_member
    errors.add(:user, "precisa ser um membro ativo da organização") unless Membership.active.exists?(user_id: user_id)
  end
end
