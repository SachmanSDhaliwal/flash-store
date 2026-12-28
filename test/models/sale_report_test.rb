require "test_helper"

# Breaks each rule on purpose, to prove that the checks notice.
class SaleReportTest < ActiveSupport::TestCase
  setup do
    @medium = variants(:medium)
    @medium.update!(stock: 100)
    @order = @medium.reserve(buyer_name: "Ana")
  end

  test "all checks pass after a normal sale" do
    @order.pay_with(FakePaymentProvider.new([ :paid ]))

    assert_equal [ :ok ], checks.uniq
  end

  test "it notices an extra sale" do
    @medium.orders.create!(price_cents: 5000, held_until: 5.minutes.from_now)

    assert_equal :broken, checks[0]
  end

  test "it notices a charge for a failed order" do
    @order.pay_with(FakePaymentProvider.new([ :declined ]))
    ProviderCharge.update_all(status: "paid")

    assert_equal :broken, checks[1]
  end

  test "it notices a charge for an order that is only held" do
    ProviderCharge.create!(idempotency_key: "order-#{@order.id}", amount_cents: 5000, status: "paid")

    assert_equal :broken, checks[1]
  end

  test "it notices a missing ledger line" do
    @order.pay_with(FakePaymentProvider.new([ :paid ]))
    LedgerEntry.where(account: "sales").delete_all

    assert_equal :broken, checks[2]
  end

  test "it notices a sale missing from the ledger, even though the ledger balances" do
    @order.pay_with(FakePaymentProvider.new([ :paid ]))
    LedgerEntry.delete_all

    assert_equal [ :ok, :broken ], checks.last(2)
  end

  test "it waits when a charge is still being confirmed" do
    @order.pay_with(FakePaymentProvider.new([ :reply_lost ] * 3))

    assert_equal :waiting, checks[3]
  end

  private

  def checks
    SaleReport.new.checks.values
  end
end
