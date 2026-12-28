class CreateProducts < ActiveRecord::Migration[8.1]
  def change
    create_table :products do |t|
      t.string :name, null: false
      t.integer :price_cents, null: false
      t.integer :stock, null: false

      t.timestamps

      t.check_constraint "stock >= 0", name: "stock_not_negative"
      t.check_constraint "price_cents > 0", name: "product_price_positive"
    end
  end
end
