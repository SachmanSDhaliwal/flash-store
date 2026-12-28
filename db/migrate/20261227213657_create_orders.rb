class CreateOrders < ActiveRecord::Migration[8.1]
  def change
    create_table :orders do |t|
      t.references :product, null: false, foreign_key: true
      t.string :buyer_name, null: false
      t.integer :price_cents, null: false
      t.string :status, null: false, default: "pending"

      t.timestamps

      t.check_constraint "price_cents > 0", name: "order_price_positive"
      t.check_constraint "status IN ('pending', 'paid', 'failed')", name: "order_status_known"
    end
  end
end
