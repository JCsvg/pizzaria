class CreateStore < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :name, :email, :phone, :password_digest, null: false
      t.string :role, default: 'client', null: false
      t.boolean :active, default: true, null: false
      t.datetime :confirmed_at, :sent_at
      t.string :code_digest
      t.integer :attempts, default: 0, null: false
      t.check_constraint "role IN ('client','staff','admin')"
    end
    add_index :users, 'lower(email)', unique: true
    create_table :auth_tokens do |t|
      t.references :user, foreign_key: true, null: false
      t.string :digest, null: false, index: { unique: true }
      t.datetime :expires_at, :last_used_at, null: false
    end
    create_table :pizzas do |t|
      t.string :name, null: false, index: { unique: true }
      t.string :description, null: false
      t.integer :price, null: false
      t.boolean :available, default: true, null: false
      t.check_constraint "price >= 0 AND trim(name) <> ''"
    end
    create_table :pickup_slots do |t|
      t.datetime :starts_at, null: false, index: { unique: true }
      t.integer :capacity, null: false
      t.check_constraint 'capacity > 0'
    end
    create_table :orders do |t|
      t.references :user, :pickup_slot, foreign_key: true, null: false
      t.string :code, null: false, index: { unique: true }
      t.string :status, default: 'confirmed', null: false
      t.integer :total, null: false
      t.check_constraint "total >= 0 AND status IN ('confirmed','preparing','ready','picked_up','cancelled')"
      t.timestamps
    end
    create_table :order_items do |t|
      t.references :order, :pizza, foreign_key: true, null: false
      t.integer :quantity, :price, null: false
      t.check_constraint 'quantity > 0 AND price >= 0'
    end
    create_table :favorites do |t|
      t.references :user, :order, foreign_key: true, null: false
      t.string :nickname
      t.index %i[user_id order_id], unique: true
    end
  end
end
