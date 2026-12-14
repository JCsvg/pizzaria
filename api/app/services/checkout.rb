class Checkout
  def self.call(user, slot_id, items)
    order = PickupSlot.transaction do
      # A segunda compra espera a primeira terminar antes de contar as vagas.
      slot = PickupSlot.lock.find(slot_id)
      raise Conflict, 'Horário lotado. Escolha outro.' if slot.remaining.zero?
      raise ArgumentError if slot.starts_at.past? || !items.is_a?(Array) || items.empty?

      purchase = user.orders.build(pickup_slot: slot)
      items.each do |row|
        raise ArgumentError unless row.respond_to?(:key?) && row[:quantity].is_a?(Integer)

        pizza = Pizza.find(row[:pizza_id])
        raise ArgumentError unless pizza.available

        purchase.order_items.build(pizza: pizza, price: pizza.price, quantity: row[:quantity])
      end
      purchase.total = purchase.order_items.sum { |i| i.price * i.quantity }
      purchase.save!
      purchase
    end
    order.notify
    order
  end
end
