# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "auth_tokens", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "digest", null: false
    t.datetime "expires_at", null: false
    t.datetime "last_used_at", null: false
    t.index ["digest"], name: "index_auth_tokens_on_digest", unique: true
    t.index ["user_id"], name: "index_auth_tokens_on_user_id"
  end

  create_table "favorites", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "order_id", null: false
    t.string "nickname"
    t.index ["order_id"], name: "index_favorites_on_order_id"
    t.index ["user_id", "order_id"], name: "index_favorites_on_user_id_and_order_id", unique: true
    t.index ["user_id"], name: "index_favorites_on_user_id"
  end

  create_table "order_items", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.bigint "pizza_id", null: false
    t.integer "quantity", null: false
    t.integer "price", null: false
    t.jsonb "extras", default: [], null: false
    t.index ["order_id"], name: "index_order_items_on_order_id"
    t.index ["pizza_id"], name: "index_order_items_on_pizza_id"
    t.check_constraint "quantity > 0 AND price >= 0"
  end

  create_table "orders", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "pickup_slot_id", null: false
    t.string "code", null: false
    t.string "status", default: "confirmed", null: false
    t.integer "total", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_orders_on_code", unique: true
    t.index ["pickup_slot_id"], name: "index_orders_on_pickup_slot_id"
    t.index ["user_id"], name: "index_orders_on_user_id"
    t.check_constraint "total >= 0 AND (status::text = ANY (ARRAY['confirmed'::character varying::text, 'preparing'::character varying::text, 'ready'::character varying::text, 'picked_up'::character varying::text, 'cancelled'::character varying::text]))"
  end

  create_table "pickup_slots", force: :cascade do |t|
    t.datetime "starts_at", null: false
    t.integer "capacity", null: false
    t.index ["starts_at"], name: "index_pickup_slots_on_starts_at", unique: true
    t.check_constraint "capacity > 0"
  end

  create_table "pizzas", force: :cascade do |t|
    t.string "name", null: false
    t.string "description", null: false
    t.integer "price", null: false
    t.boolean "available", default: true, null: false
    t.index ["name"], name: "index_pizzas_on_name", unique: true
    t.check_constraint "price >= 0 AND TRIM(BOTH FROM name) <> ''::text"
  end

  create_table "users", force: :cascade do |t|
    t.string "name", null: false
    t.string "email", null: false
    t.string "phone", null: false
    t.string "password_digest", null: false
    t.string "role", default: "client", null: false
    t.boolean "active", default: true, null: false
    t.datetime "confirmed_at"
    t.datetime "sent_at"
    t.string "code_digest"
    t.integer "attempts", default: 0, null: false
    t.index "lower((email)::text)", name: "index_users_on_lower_email", unique: true
    t.check_constraint "role::text = ANY (ARRAY['client'::character varying::text, 'staff'::character varying::text, 'admin'::character varying::text])"
  end

  add_foreign_key "auth_tokens", "users"
  add_foreign_key "favorites", "orders"
  add_foreign_key "favorites", "users"
  add_foreign_key "order_items", "orders"
  add_foreign_key "order_items", "pizzas"
  add_foreign_key "orders", "pickup_slots"
  add_foreign_key "orders", "users"
end
