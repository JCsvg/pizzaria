class Favorite < ActiveRecord::Base
  belongs_to :order
  belongs_to :user
  validates :order_id, uniqueness: { scope: :user_id }
  validate { errors.add(:order, :invalid) if order && order.user_id != user_id }
end
