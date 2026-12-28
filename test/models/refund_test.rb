require "test_helper"

class RefundTest < ActiveSupport::TestCase
  setup do
    @order = variants(:medium).reserve(buyer_name: "Ana")
    @order.pay_with(FakePaymentProvider.new([ :paid ]))
  end

  test "a refund gives the money back and the ledger returns to zero" do
    refund(:refunded)

    cash = LedgerEntry.where(account: "cash")
    assert_equal "refunded", @order.reload.status
    assert_equal [ 5000 ], ProviderRefund.pluck(:amount_cents)
    assert_equal 0, cash.sum(:debit_cents) - cash.sum(:credit_cents)
    assert LedgerEntry.balanced?
  end

  test "refunding again does nothing" do
    2.times { refund(:refunded) }

    assert_equal 1, ProviderRefund.count
    assert_equal 2, LedgerEntry.where(kind: "refund").count
  end

  test "a lost reply is retried and the buyer is refunded once" do
    refund(:reply_lost, :refunded)

    assert_equal "refunded", @order.reload.status
    assert_equal 1, ProviderRefund.count
  end

  test "the worker finishes a refund that kept timing out" do
    refund(:reply_lost, :reply_lost, :reply_lost)
    assert_equal "refunding", @order.reload.status
    assert_equal 0, LedgerEntry.where(kind: "refund").count

    travel 6.minutes do
      ResolveStuckOrdersJob.perform_now(FakePaymentProvider.new([ :refunded ]))
    end

    assert_equal "refunded", @order.reload.status
    assert_equal 1, ProviderRefund.count
    assert_equal 2, LedgerEntry.where(kind: "refund").count
  end

  test "an order that was never paid cannot be refunded" do
    variants(:medium).update!(stock: 1)
    unpaid = variants(:medium).reserve(buyer_name: "Ben")

    unpaid.refund_with(FakePaymentProvider.new([ :refunded ]))

    assert_equal "held", unpaid.reload.status
    assert_equal 0, ProviderRefund.count
  end

  test "a refund does not put the item back on sale" do
    refund(:refunded)

    assert_equal 0, @order.variant.reload.stock
  end

  private

  def refund(*events)
    Order.find(@order.id).refund_with(FakePaymentProvider.new(events))
  end
end
