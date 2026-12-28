class CreatePaymentTriesAndRaces < ActiveRecord::Migration[8.1]
  def change
    create_table :payment_tries do |t|
      t.references :order, null: false, foreign_key: true
      t.string :kind, null: false
      t.string :result, null: false
      t.string :made_by, null: false
      t.boolean :repeat, null: false, default: false

      t.datetime :created_at, null: false

      t.check_constraint "kind IN ('payment', 'refund')", name: "try_kind_known"
      t.check_constraint "result IN ('no_answer', 'paid', 'declined', 'refunded')", name: "try_result_known"
      t.check_constraint "made_by IN ('checkout', 'worker')", name: "try_made_by_known"
    end

    create_table :races do |t|
      t.datetime :finished_at

      t.timestamps
    end

    create_table :race_lanes do |t|
      t.references :race, null: false, foreign_key: true
      t.boolean :locked, null: false
      t.integer :stock, null: false
      t.integer :sold, null: false, default: 0
    end
  end
end
