class User < ActiveRecord::Base
  has_secure_password
  has_many :auth_tokens
  has_many :orders
  has_many :favorites
  normalizes :email, with: ->(value) { value.strip.downcase }
  validates :name, :phone, presence: true
  validates :email, format: URI::MailTo::EMAIL_REGEXP, uniqueness: true
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :role, inclusion: { in: %w[client staff admin] }

  def as_json(*)
    slice(:id, :name, :email, :phone, :role, :active, :confirmed_at)
  end

  def send_code
    code = format('%06d', SecureRandom.random_number(1_000_000))
    update!(code_digest: BCrypt::Password.create(code), sent_at: Time.current, attempts: 0)
    StoreMailer.notice(email, 'Confirme seu cadastro', "Código válido por 15 minutos: #{code}").deliver_later
  end
end
