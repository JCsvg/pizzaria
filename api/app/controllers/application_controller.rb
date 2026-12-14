class ApplicationController < ActionController::API
  wrap_parameters false
  before_action :authenticate
  rescue_from ActiveRecord::RecordNotFound do
    problem(404, 'Registro não encontrado')
  end
  rescue_from ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique, ArgumentError,
              ActionController::ParameterMissing, ActiveRecord::RangeError do
    problem(422, 'Verifique os dados e se o registro já existe')
  end
  rescue_from Conflict, ActiveRecord::InvalidForeignKey do
    problem(409, 'Operação em conflito com registros existentes')
  end

  private

  def problem(status, message, code = Rack::Utils::HTTP_STATUS_CODES[status].parameterize(separator: '_'))
    render json: { error: { code: code, message: message, details: {} } }, status: status
  end

  def authenticate
    raw = request.authorization.to_s[/\ABearer (.+)\z/, 1]
    @session = AuthToken.where('expires_at > ?', Time.current).find_by(digest: Digest::SHA256.hexdigest(raw.to_s))
    @user = @session&.user
    return problem(401, 'Entre novamente') unless @user&.active

    @session.update!(last_used_at: Time.current)
  end

  def allow_roles(*roles)
    problem(403, 'Sem permissão') unless roles.include?(@user.role)
  end
end
