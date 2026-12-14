class SessionsController < ApplicationController
  skip_before_action :authenticate, except: %i[me logout]
  rate_limit to: 20, within: 1.minute, only: :login, name: 'ip', with: -> { problem(429, 'Aguarde um minuto') }
  rate_limit to: 6, within: 1.minute, only: :login, name: 'email', by: -> { email }, with: -> { problem(429, 'Aguarde um minuto') }
  rate_limit to: 2, within: 5.minutes, only: :resend, by: -> { email }, with: -> { problem(429, 'Aguarde cinco minutos') }

  def signup
    user = User.create!(params.permit(:email, :phone, :name, :password))
    user.send_code
    render json: user, status: 201
  end

  def confirm
    User.transaction do
      user = User.lock.find_by(email: email)
      if user&.code_digest && user.sent_at > 15.minutes.ago && user.attempts < 5
        if BCrypt::Password.new(user.code_digest) == params[:code].to_s
          user.update!(confirmed_at: Time.current, code_digest: nil)
          return render json: user
        end
        user.increment!(:attempts)
      end
      problem(422, 'Código inválido ou expirado')
    end
  end

  def resend
    User.find_by(email: email, confirmed_at: nil)&.send_code
    render json: {}
  end

  def login
    user = User.authenticate_by(email: email, password: params[:password].to_s)
    return problem(401, 'Credenciais inválidas') unless user&.active

    token = SecureRandom.hex(32)
    user.auth_tokens.create!(digest: Digest::SHA256.hexdigest(token), expires_at: 7.days.from_now, last_used_at: Time.current)
    render json: { token: token, user: user }
  end

  def logout
    @session.destroy!
    head 204
  end

  def me
    render json: @user
  end

  private

  def email
    params[:email].to_s.strip.downcase
  end
end
