# Charges the buyer in the background, so their page does not have to wait. If
# this job is lost, the order is pending, so ResolveStuckOrdersJob finishes it.
class PayOrderJob < ApplicationJob
  def perform(order, test_card)
    order.pay_with(FakePaymentProvider.for_card(test_card))
  end
end
