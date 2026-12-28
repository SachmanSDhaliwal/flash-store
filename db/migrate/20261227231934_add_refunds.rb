class AddRefunds < ActiveRecord::Migration[8.1]
  def change
    remove_check_constraint :orders, "status IN ('pending', 'paid', 'failed')", name: "order_status_known"
    add_check_constraint :orders, "status IN ('pending', 'paid', 'failed', 'refunding', 'refunded')",
      name: "order_status_known"

    create_table :provider_refunds do |t|
      t.string :idempotency_key, null: false, index: { unique: true }
      t.integer :amount_cents, null: false

      t.timestamps

      t.check_constraint "amount_cents > 0", name: "refund_amount_positive"
    end
  end
end
