class CreateLedgerEntries < ActiveRecord::Migration[8.1]
  def change
    create_table :ledger_entries do |t|
      t.references :order, null: false, foreign_key: true, index: false
      t.string :kind, null: false
      t.string :account, null: false
      t.integer :debit_cents, null: false, default: 0
      t.integer :credit_cents, null: false, default: 0

      t.datetime :created_at, null: false

      # The same sale or refund cannot be written down twice.
      t.index [ :order_id, :kind, :account ], unique: true

      t.check_constraint "kind IN ('sale', 'refund')", name: "ledger_kind_known"
      t.check_constraint "account IN ('cash', 'sales')", name: "ledger_account_known"
      t.check_constraint "(debit_cents > 0 AND credit_cents = 0) OR (debit_cents = 0 AND credit_cents > 0)",
        name: "ledger_one_side_only"
    end
  end
end
