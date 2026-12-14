class Pizza < ActiveRecord::Base
  validates :name, presence: true, uniqueness: true
  validates :description, presence: true
  validates :price, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
end
