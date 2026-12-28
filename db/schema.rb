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

ActiveRecord::Schema[8.1].define(version: 2026_12_28_161404) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "ledger_entries", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.string "kind", null: false
    t.string "account", null: false
    t.integer "debit_cents", default: 0, null: false
    t.integer "credit_cents", default: 0, null: false
    t.datetime "created_at", null: false
    t.index ["order_id", "kind", "account"], name: "index_ledger_entries_on_order_id_and_kind_and_account", unique: true
    t.check_constraint "account::text = ANY (ARRAY['cash'::character varying, 'sales'::character varying]::text[])", name: "ledger_account_known"
    t.check_constraint "debit_cents > 0 AND credit_cents = 0 OR debit_cents = 0 AND credit_cents > 0", name: "ledger_one_side_only"
    t.check_constraint "kind::text = ANY (ARRAY['sale'::character varying, 'refund'::character varying]::text[])", name: "ledger_kind_known"
  end

  create_table "orders", force: :cascade do |t|
    t.string "buyer_name"
    t.integer "price_cents", null: false
    t.string "status", default: "held", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "checkout_key", default: -> { "gen_random_uuid()" }, null: false
    t.bigint "variant_id", null: false
    t.string "email"
    t.datetime "held_until", null: false
    t.uuid "token", default: -> { "gen_random_uuid()" }, null: false
    t.index ["checkout_key"], name: "index_orders_on_checkout_key", unique: true
    t.index ["token"], name: "index_orders_on_token", unique: true
    t.index ["variant_id"], name: "index_orders_on_variant_id"
    t.check_constraint "(status::text = ANY (ARRAY['held'::character varying, 'expired'::character varying]::text[])) OR buyer_name IS NOT NULL", name: "buyer_known_before_payment"
    t.check_constraint "price_cents > 0", name: "order_price_positive"
    t.check_constraint "status::text = ANY (ARRAY['held'::character varying, 'pending'::character varying, 'paid'::character varying, 'failed'::character varying, 'expired'::character varying, 'refunding'::character varying, 'refunded'::character varying]::text[])", name: "order_status_known"
  end

  create_table "payment_tries", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.string "kind", null: false
    t.string "result", null: false
    t.string "made_by", null: false
    t.boolean "repeat", default: false, null: false
    t.datetime "created_at", null: false
    t.index ["order_id"], name: "index_payment_tries_on_order_id"
    t.check_constraint "kind::text = ANY (ARRAY['payment'::character varying, 'refund'::character varying]::text[])", name: "try_kind_known"
    t.check_constraint "made_by::text = ANY (ARRAY['checkout'::character varying, 'worker'::character varying]::text[])", name: "try_made_by_known"
    t.check_constraint "result::text = ANY (ARRAY['no_answer'::character varying, 'paid'::character varying, 'declined'::character varying, 'refunded'::character varying]::text[])", name: "try_result_known"
  end

  create_table "products", force: :cascade do |t|
    t.string "name", null: false
    t.integer "price_cents", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.check_constraint "price_cents > 0", name: "product_price_positive"
  end

  create_table "provider_charges", force: :cascade do |t|
    t.string "idempotency_key", null: false
    t.integer "amount_cents", null: false
    t.string "status", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["idempotency_key"], name: "index_provider_charges_on_idempotency_key", unique: true
    t.check_constraint "amount_cents > 0", name: "charge_amount_positive"
    t.check_constraint "status::text = ANY (ARRAY['paid'::character varying, 'declined'::character varying]::text[])", name: "charge_status_known"
  end

  create_table "provider_refunds", force: :cascade do |t|
    t.string "idempotency_key", null: false
    t.integer "amount_cents", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["idempotency_key"], name: "index_provider_refunds_on_idempotency_key", unique: true
    t.check_constraint "amount_cents > 0", name: "refund_amount_positive"
  end

  create_table "race_lanes", force: :cascade do |t|
    t.bigint "race_id", null: false
    t.boolean "locked", null: false
    t.integer "stock", null: false
    t.integer "sold", default: 0, null: false
    t.index ["race_id"], name: "index_race_lanes_on_race_id"
  end

  create_table "races", force: :cascade do |t|
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "variants", force: :cascade do |t|
    t.bigint "product_id", null: false
    t.string "size", null: false
    t.integer "stock", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["product_id", "size"], name: "index_variants_on_product_id_and_size", unique: true
    t.check_constraint "stock >= 0", name: "variant_stock_not_negative"
  end

  add_foreign_key "ledger_entries", "orders"
  add_foreign_key "orders", "variants"
  add_foreign_key "payment_tries", "orders"
  add_foreign_key "race_lanes", "races"
  add_foreign_key "variants", "products"
end
