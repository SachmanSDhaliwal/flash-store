# Moves stock from the product to its sizes, and lets an order be held before payment.
class AddSizesAndHolds < ActiveRecord::Migration[8.1]
  STATUSES = "'held', 'pending', 'paid', 'failed', 'expired', 'refunding', 'refunded'"

  def up
    create_table :variants do |t|
      t.references :product, null: false, foreign_key: true, index: false
      t.string :size, null: false
      t.integer :stock, null: false

      t.timestamps

      t.index [ :product_id, :size ], unique: true
      t.check_constraint "stock >= 0", name: "variant_stock_not_negative"
    end

    add_reference :orders, :variant, foreign_key: true
    add_column :orders, :email, :string
    add_column :orders, :held_until, :datetime
    add_column :orders, :token, :uuid, null: false, default: -> { "gen_random_uuid()" }
    add_index :orders, :token, unique: true

    move_existing_data

    change_column_null :orders, :variant_id, false
    change_column_null :orders, :held_until, false
    change_column_null :orders, :buyer_name, true
    change_column_default :orders, :status, "held"
    remove_check_constraint :orders, name: "order_status_known"
    add_check_constraint :orders, "status IN (#{STATUSES})", name: "order_status_known"
    add_check_constraint :orders, "status IN ('held', 'expired') OR buyer_name IS NOT NULL", name: "buyer_known_before_payment"

    remove_reference :orders, :product, foreign_key: true
    remove_check_constraint :products, name: "stock_not_negative"
    remove_column :products, :stock
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end

  private

  # Existing orders become size M, and the remaining stock is shared between sizes.
  def move_existing_data
    { "S" => "stock * 20 / 100", "L" => "stock * 30 / 100", "XL" => "stock * 20 / 100",
      "M" => "stock - stock * 20 / 100 * 2 - stock * 30 / 100" }.each do |size, share|
      execute <<~SQL
        INSERT INTO variants (product_id, size, stock, created_at, updated_at)
        SELECT id, '#{size}', #{share}, now(), now() FROM products
      SQL
    end
    execute <<~SQL
      UPDATE orders SET held_until = orders.created_at, variant_id = variants.id
      FROM variants WHERE variants.product_id = orders.product_id AND variants.size = 'M'
    SQL
  end
end
