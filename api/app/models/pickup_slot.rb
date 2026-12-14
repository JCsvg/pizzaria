class PickupSlot < ActiveRecord::Base
  has_many :orders
  validates :starts_at, presence: true, uniqueness: true
  validates :capacity, numericality: { only_integer: true, greater_than: 0 }

  def remaining
    capacity - orders.where.not(status: "cancelled").count
  end
end
