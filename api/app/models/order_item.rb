class OrderItem < ActiveRecord::Base
  belongs_to :order
  belongs_to :pizza
  validates :quantity, numericality: { only_integer: true, greater_than: 0 }
end
