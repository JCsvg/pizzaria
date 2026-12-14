class AddExtras < ActiveRecord::Migration[8.1]
  def change
    # Cada item mantém um retrato dos adicionais vendidos e dos preços da época.
    add_column :order_items, :extras, :jsonb, null: false, default: []
  end
end
