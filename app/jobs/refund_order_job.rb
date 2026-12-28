class RefundOrderJob < ApplicationJob
  def perform(order)
    order.refund_with(FakePaymentProvider.new)
  end
end
