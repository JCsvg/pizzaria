class Order < ActiveRecord::Base
  belongs_to :user
  belongs_to :pickup_slot
  has_many :order_items
  validates :order_items, presence: true
  has_secure_token :code
  FLOW = %w[confirmed preparing ready picked_up].freeze

  def advance!(target)
    with_lock do
      index = FLOW.index(status)
      raise Conflict unless index && index < 3 && [FLOW[index + 1], 'cancelled'].include?(target)

      update!(status: target)
    end
    notify if target == 'cancelled'
  end

  def details
    attributes.merge(slot: pickup_slot, items: order_items.map { |i| i.attributes.merge(name: i.pizza.name) })
  end

  def notify
    title = status == 'cancelled' ? 'Pedido cancelado' : 'Pedido confirmado'
    lines = order_items.map do |item|
      description = [item.pizza.name, *item.extras.pluck("name")].join(" + ")
      "#{item.quantity} x #{description} a #{money(item.price)}"
    end
    lines << "Total #{money(total)}. Retirada em #{pickup_slot.starts_at.strftime('%d/%m às %H:%M')}."
    StoreMailer.notice(user.email, "#{title} · #{code}", lines.join("\n")).deliver_later
  end

  private

  def money(value)
    format('R$ %.2f', value / 100.0).tr('.', ',')
  end
end
