require "test_helper"

class FlashSaleTest < ActiveSupport::TestCase
  # Each buyer needs a separate database connection, so these tests really save
  # their data instead of undoing it automatically. We clean up in teardown.
  self.use_transactional_tests = false

  setup do
    product = Product.create!(name: "Flash hoodie", price_cents: 5000)
    @medium = product.variants.create!(size: "M", stock: 100)
  end

  teardown do
    LedgerEntry.delete_all
    PaymentTry.delete_all
    ProviderCharge.delete_all
    ProviderRefund.delete_all
    Order.delete_all
    Variant.delete_all
    Product.delete_all
  end

  test "500 buyers going after 100 items get exactly 100 orders" do
    results = rush(500) { |name| Variant.find(@medium.id).reserve(buyer_name: name) }

    assert_equal 500, results.size
    assert_equal 100, results.compact.size
    assert_equal 100, @medium.orders.count
    assert_equal 0, @medium.reload.stock
  end

  test "nobody is charged wrongly when payments fail during the rush" do
    rush(500) do |name|
      order = Variant.find(@medium.id).reserve(buyer_name: name)
      order&.pay_with(FakePaymentProvider.new)
    end

    orders = @medium.orders.to_a
    charged = ProviderCharge.where(status: "paid").pluck(:idempotency_key)
    keys = ->(status) { orders.select { |o| o.status == status }.map { |o| "order-#{o.id}" } }

    assert_equal 100, @medium.reload.stock + keys["paid"].size + keys["pending"].size
    assert_empty keys["paid"] - charged, "every paid order was charged"
    assert_empty keys["failed"] & charged, "no failed order was charged"
    assert_equal charged.uniq, charged, "no order was charged twice"
    assert LedgerEntry.balanced?
    assert_equal keys["paid"].size * 5000, LedgerEntry.where(account: "cash").sum(:debit_cents)
  end

  test "the worker finishes every order left stuck by the rush" do
    # Every buyer's payment times out. Half were charged and half were not.
    turn = Queue.new
    50.times { turn << :reply_lost << :request_lost }
    rush(500) do |name|
      order = Variant.find(@medium.id).reserve(buyer_name: name)
      order&.pay_with(FakePaymentProvider.new([ turn.pop ] * 3))
    end
    assert_equal 100, @medium.orders.where(status: "pending").count
    assert_equal 50, ProviderCharge.count

    travel 6.minutes do
      ResolveStuckOrdersJob.perform_now(FakePaymentProvider.new([ :paid ] * 100))
    end

    assert_equal 100, @medium.orders.where(status: "paid").count
    assert_equal 100, ProviderCharge.where(status: "paid").count
    assert LedgerEntry.balanced?
    assert_equal ProviderCharge.where(status: "paid").sum(:amount_cents),
      LedgerEntry.where(account: "cash").sum(:debit_cents)
    assert_equal 0, @medium.reload.stock
  end

  test "clicking buy 100 times at once makes one order and one charge" do
    key = SecureRandom.uuid

    rush(100) do
      order = Variant.find(@medium.id).reserve(buyer_name: "Ana", checkout_key: key)
      order.pay_with(FakePaymentProvider.new([ :paid ]))
    end

    assert_equal [ "paid" ], @medium.orders.pluck(:status)
    assert_equal 1, ProviderCharge.count
    assert_equal 2, LedgerEntry.count
    assert_equal 99, @medium.reload.stock
  end

  test "when time runs out just as buyers pay, each order is either paid or expired" do
    orders = 50.times.map { |n| @medium.reserve(buyer_name: "Buyer #{n}") }
    actions = orders.flat_map { |order| [ [ :pay, order.id ], [ :expire, order.id ] ] }.each_slice(2).flat_map(&:shuffle)

    rush(actions) do |action, id|
      order = Order.find(id)
      action == :pay ? order.pay_with(FakePaymentProvider.new([ :paid ])) : order.release_hold
    end

    paid = @medium.orders.where(status: "paid").count
    expired = @medium.orders.where(status: "expired").count
    assert_equal 50, paid + expired
    assert_equal paid, ProviderCharge.count
    assert_equal 100, @medium.reload.stock + paid
  end

  test "clicking refund 100 times at once refunds the buyer once" do
    order = @medium.reserve(buyer_name: "Ana")
    order.pay_with(FakePaymentProvider.new([ :paid ]))

    rush(100) { Order.find(order.id).refund_with(FakePaymentProvider.new([ :refunded ])) }

    assert_equal "refunded", order.reload.status
    assert_equal 1, ProviderRefund.count
    assert_equal 2, LedgerEntry.where(kind: "refund").count
    assert LedgerEntry.balanced?
  end

  private

  # Runs the block once per item, with 20 at a time. A number means that many buyers.
  def rush(items)
    items = items.times.map { |n| "Buyer #{n + 1}" } if items.is_a?(Integer)
    waiting = Queue.new
    items.each { |item| waiting << item }
    waiting.close

    20.times.map do
      Thread.new do
        results = []
        while (item = waiting.pop)
          results << yield(*item)
        end
        results
      ensure
        ActiveRecord::Base.connection_handler.clear_active_connections!
      end
    end.flat_map(&:value)
  end
end
