require "test_helper"

class ResolveStuckOrdersJobTest < ActiveSupport::TestCase
  setup do
    @order = variants(:medium).reserve(buyer_name: "Ana")
    @order.start_payment
  end

  test "a buyer who was already charged gets a paid order and no second charge" do
    @order.pay_with(FakePaymentProvider.new([ :reply_lost ] * 3))
    assert_equal "pending", @order.reload.status

    run_worker_later(:paid)

    assert_equal "paid", @order.reload.status
    assert_equal 1, ProviderCharge.count
  end

  test "an order whose app crashed just before charging is charged once" do
    run_worker_later(:paid)

    assert_equal "paid", @order.reload.status
    assert_equal 1, ProviderCharge.count
  end

  test "a declined stuck order puts the item back" do
    run_worker_later(:declined)

    assert_equal "failed", @order.reload.status
    assert_equal 1, @order.variant.reload.stock
  end

  test "an order that still times out is left for the next run" do
    run_worker_later(:request_lost, :request_lost, :request_lost)
    assert_equal "pending", @order.reload.status

    run_worker_later(:paid)
    assert_equal "paid", @order.reload.status
  end

  test "a new order is left alone" do
    ResolveStuckOrdersJob.perform_now(FakePaymentProvider.new([ :paid ]))

    assert_equal "pending", @order.reload.status
  end

  private

  def run_worker_later(*events)
    travel 6.minutes do
      ResolveStuckOrdersJob.perform_now(FakePaymentProvider.new(events))
    end
  end
end
