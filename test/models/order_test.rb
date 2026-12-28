require "test_helper"

class OrderTest < ActiveSupport::TestCase
  test "an order keeps its price when the product price changes" do
    order = variants(:medium).reserve
    products(:hoodie).update!(price_cents: 6000)

    assert_equal 5000, order.reload.price_cents
  end

  test "the database refuses an unknown status" do
    order = variants(:medium).reserve(buyer_name: "Ana")
    error = assert_raises(ActiveRecord::StatementInvalid) { order.update!(status: "banana") }

    assert_match "order_status_known", error.message
  end

  test "the database refuses to charge an order with no name" do
    error = assert_raises(ActiveRecord::StatementInvalid) { variants(:medium).reserve.start_payment }

    assert_match "buyer_known_before_payment", error.message
  end

  test "a successful payment marks the order paid" do
    order = pay(:paid)

    assert_equal "paid", order.status
    assert_equal 0, order.variant.reload.stock
  end

  test "a declined payment fails the order and puts the item back" do
    order = pay(:declined)

    assert_equal "failed", order.status
    assert_equal 1, order.variant.reload.stock
  end

  test "a lost reply is retried and the buyer is charged once" do
    order = pay(:reply_lost, :paid)

    assert_equal "paid", order.status
    assert_equal 1, ProviderCharge.count
  end

  test "a lost request is retried" do
    assert_equal "paid", pay(:request_lost, :paid).status
  end

  test "if every try times out, the order stays pending and keeps its item" do
    order = pay(:request_lost, :reply_lost, :reply_lost)

    assert_equal "pending", order.status
    assert_equal 0, order.variant.reload.stock
  end

  test "a finished order is never charged again" do
    order = pay(:declined)
    order.pay_with(FakePaymentProvider.new([ :paid ]))

    assert_equal "failed", order.status
    assert_equal 0, ProviderCharge.where(status: "paid").count
  end

  test "two copies of a declined order put the item back only once" do
    order = variants(:medium).reserve(buyer_name: "Ana")
    copy = Order.find(order.id)

    order.pay_with(FakePaymentProvider.new([ :declined ]))
    copy.pay_with(FakePaymentProvider.new([ :declined ]))

    assert_equal 1, order.variant.reload.stock
  end

  test "a paid order writes one balanced sale in the ledger" do
    order = pay(:reply_lost, :paid)

    lines = LedgerEntry.where(order: order).order(:account).pluck(:kind, :account, :debit_cents, :credit_cents)
    assert_equal [ [ "sale", "cash", 5000, 0 ], [ "sale", "sales", 0, 5000 ] ], lines
  end

  test "an order that is not paid writes nothing in the ledger" do
    pay(:declined)

    assert_equal 0, LedgerEntry.count
  end

  test "if the ledger cannot be written, the order is not marked paid" do
    order = variants(:medium).reserve(buyer_name: "Ana")
    LedgerEntry.create!(order: order, kind: "sale", account: "sales", credit_cents: 5000)

    assert_raises(ActiveRecord::RecordNotUnique) { order.pay_with(FakePaymentProvider.new([ :paid ])) }

    assert_equal "pending", order.reload.status
    assert_equal 1, LedgerEntry.count
  end

  private

  def pay(*events)
    order = variants(:medium).reserve(buyer_name: "Ana")
    order.pay_with(FakePaymentProvider.new(events))
    order.reload
  end
end
