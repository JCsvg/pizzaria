class StoreController < ApplicationController
  skip_before_action :authenticate, only: %i[pizzas slots]
  before_action(only: %i[queue advance]) { allow_roles('staff', 'admin') }
  before_action(except: %i[queue advance pizzas slots]) { allow_roles('client') }

  def pizzas
    render json: Pizza.where(available: true).order(:id).map { |p| p.attributes.merge(extras: Extra::MENU) }
  end

  def slots
    render json: PickupSlot.where('starts_at > ?', Time.current).order(:starts_at).as_json(methods: :remaining)
  end

  def create
    return problem(403, 'Confirme seu e-mail', 'account_not_confirmed') unless @user.confirmed_at

    render json: Checkout.call(@user, params[:pickup_slot_id], params[:items]).details, status: 201
  rescue Conflict
    problem(409, 'Horário lotado. Escolha outro.', 'slot_full')
  end

  def history
    render json: @user.orders.includes(:pickup_slot, order_items: :pizza).order(id: :desc).map(&:details)
  end

  def show
    render json: @user.orders.find_by!(code: params[:code]).details
  end

  def favorites
    render json: @user.favorites.map { |f| f.attributes.merge(order: f.order.details) }
  end

  def save
    order = @user.orders.find(params[:order_id])
    render json: @user.favorites.create!(order: order, nickname: params[:nickname]), status: 201
  end

  def remove
    @user.favorites.find(params[:id]).destroy!
    head 204
  end

  def queue
    day = params[:date] ? Date.iso8601(params[:date]) : Date.current
    orders = Order.joins(:pickup_slot).where(pickup_slots: { starts_at: day.all_day }).order('pickup_slots.starts_at')
    orders = orders.where(status: params[:status]) if params[:status].present?
    render json: orders.includes(:pickup_slot, order_items: :pizza).map(&:details)
  end

  def advance
    order = Order.find_by!(code: params[:code])
    order.advance!(params[:status])
    render json: order.details
  end
end
