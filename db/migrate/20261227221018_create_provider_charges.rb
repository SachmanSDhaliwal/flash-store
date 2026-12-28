class CreateProviderCharges < ActiveRecord::Migration[8.1]
  def change
    create_table :provider_charges do |t|
      t.string :idempotency_key, null: false, index: { unique: true }
      t.integer :amount_cents, null: false
      t.string :status, null: false

      t.timestamps

      t.check_constraint "amount_cents > 0", name: "charge_amount_positive"
      t.check_constraint "status IN ('paid', 'declined')", name: "charge_status_known"
    end
  end
end
