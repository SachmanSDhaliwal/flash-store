require "test_helper"

class ReleaseExpiredHoldsJobTest < ActiveSupport::TestCase
  setup { @order = variants(:medium).reserve(buyer_name: "Ana") }

  test "a hold that ran out goes back on sale" do
    travel(6.minutes) { 2.times { ReleaseExpiredHoldsJob.perform_now } }

    assert_equal "expired", @order.reload.status
    assert_equal 1, @order.variant.reload.stock
  end

  test "a hold with time left is kept" do
    travel(4.minutes) { ReleaseExpiredHoldsJob.perform_now }

    assert_equal "held", @order.reload.status
    assert_equal 0, @order.variant.reload.stock
  end

  test "an order that may have been charged never expires" do
    @order.pay_with(FakePaymentProvider.new([ :reply_lost ] * 3))

    travel(1.day) { ReleaseExpiredHoldsJob.perform_now }

    assert_equal "pending", @order.reload.status
    assert_equal 0, @order.variant.reload.stock
  end

  test "a buyer cannot pay after the hold runs out" do
    travel(6.minutes) { @order.pay_with(FakePaymentProvider.new([ :paid ])) }

    assert_equal "held", @order.reload.status
    assert_equal 0, ProviderCharge.count
  end
end
