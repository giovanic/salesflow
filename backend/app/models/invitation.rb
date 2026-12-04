class Invitation < ApplicationRecord
  TTL = 7.days

  acts_as_tenant :organization

  belongs_to :role
  belongs_to :invited_by, class_name: "User", optional: true
  belongs_to :accepted_by, class_name: "User", optional: true

  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :email, presence: true, length: { maximum: 254 }, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :token_digest, presence: true, uniqueness: true
  validate :role_belongs_to_organization

  before_validation :assign_token, on: :create

  scope :pending, -> { where(accepted_at: nil, revoked_at: nil).where("expires_at > ?", Time.current) }

  attr_reader :token

  def self.digest(token) = OpenSSL::Digest::SHA256.hexdigest(token.to_s)

  # Busca pública pelo token do link do convite: ainda não há organização no contexto.
  def self.find_by_token(token)
    return if token.blank?

    ActsAsTenant.without_tenant do
      includes(:organization, :role).find_by(token_digest: digest(token))
    end
  end

  def status
    return "accepted" if accepted_at
    return "revoked" if revoked_at
    return "expired" if expires_at <= Time.current

    "pending"
  end

  def pending? = status == "pending"

  # Gera um token novo (invalida o link anterior). Só o resumo SHA-256 é persistido.
  def regenerate_token!
    assign_token(force: true)
    self.expires_at = TTL.from_now
    save!
    token
  end

  private

  def assign_token(force: false)
    return if token_digest.present? && !force

    @token = SecureRandom.urlsafe_base64(32)
    self.token_digest = self.class.digest(@token)
    self.expires_at = TTL.from_now if force || expires_at.nil?
  end

  def role_belongs_to_organization
    return if role.nil? || role.organization_id == organization_id

    errors.add(:role, "não pertence a esta organização")
  end
end
