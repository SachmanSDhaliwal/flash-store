class AddCheckoutKeyToOrders < ActiveRecord::Migration[8.1]
  def change
    # The default gives each existing order its own random key.
    add_column :orders, :checkout_key, :uuid, null: false, default: -> { "gen_random_uuid()" }
    add_index :orders, :checkout_key, unique: true
  end
end
