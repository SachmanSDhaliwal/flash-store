# Puts items back on sale when the buyer ran out of time to pay.
class ReleaseExpiredHoldsJob < ApplicationJob
  def perform
    Order.where(status: "held", held_until: ..Time.current).find_each(&:release_hold_if_expired)
  end
end
