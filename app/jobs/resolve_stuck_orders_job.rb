# Finds orders stuck in the middle of a payment or refund, and finishes them.
class ResolveStuckOrdersJob < ApplicationJob
  STUCK_AFTER = 1.minute

  def perform(provider = FakePaymentProvider.new, stuck_after: STUCK_AFTER)
    stuck = Order.where(status: [ "pending", "refunding" ], updated_at: ..stuck_after.ago)

    stuck.find_each do |order|
      if order.status == "pending"
        order.pay_with(provider, made_by: "worker")
      else
        order.refund_with(provider, made_by: "worker")
      end
    end
  end
end
