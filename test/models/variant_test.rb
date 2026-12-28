require "test_helper"

class VariantTest < ActiveSupport::TestCase
  setup { @medium = variants(:medium) }

  test "stock can reach zero" do
    @medium.update!(stock: 0)

    assert_equal 0, @medium.reload.stock
  end

  test "the database refuses negative stock" do
    error = assert_raises(ActiveRecord::StatementInvalid) { @medium.update!(stock: -1) }

    assert_match "variant_stock_not_negative", error.message
  end

  test "reserving takes one item and holds it for five minutes" do
    freeze_time do
      order = @medium.reserve

      assert_equal 0, @medium.reload.stock
      assert_equal [ "held", 5000, 5.minutes.from_now ], [ order.status, order.price_cents, order.held_until ]
    end
  end

  test "a sold out size gives no order and leaves stock at zero" do
    @medium.reserve

    assert_no_difference("Order.count") { assert_nil @medium.reserve }
    assert_equal 0, @medium.reload.stock
  end

  test "reserving one size leaves the others alone" do
    variants(:large).update!(stock: 3)
    @medium.reserve

    assert_equal 3, variants(:large).reload.stock
  end

  test "the same page cannot hold two sizes" do
    variants(:large).update!(stock: 3)
    key = SecureRandom.uuid

    first = @medium.reserve(checkout_key: key)
    second = variants(:large).reserve(checkout_key: key)

    assert_equal first, second
    assert_equal 3, variants(:large).reload.stock
  end

  test "the mock product has 100 items" do
    assert_equal 100, Product.create_mock!.variants.sum(:stock)
  end
end
