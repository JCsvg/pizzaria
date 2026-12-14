class AdminController < ApplicationController
  before_action { allow_roles('admin') }
  MODELS = { 'users' => User, 'pizzas' => Pizza, 'pickup_slots' => PickupSlot }.freeze

  def index
    render json: model.order(:id)
  end

  def create
    data = model == User ? params.permit(:name, :email, :password, :phone).merge(role: 'staff', confirmed_at: Time.current) : fields
    render json: model.create!(data), status: 201
  end

  def update
    model.transaction do
      # Bloqueie todos os administradores na mesma ordem antes de contar os ativos.
      User.where(role: 'admin').order(:id).lock.load if model == User
      row = model.lock.find(params[:id])
      row.update!(fields)
      raise Conflict if model == PickupSlot && row.remaining.negative?
      if model == User
        raise Conflict unless User.exists?(role: 'admin', active: true)
        row.auth_tokens.delete_all unless row.active
      end
      render json: row
    end
  end

  def destroy
    model.find(params[:id]).destroy!
    head 204
  end

  private

  def model
    MODELS.fetch(request.path_parameters[:resource])
  end

  def fields
    return params.permit(:role, :active) if model == User
    return params.permit(:starts_at, :capacity) if model == PickupSlot

    params.permit(:name, :description, :price, :available)
  end
end
