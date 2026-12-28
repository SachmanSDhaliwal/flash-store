# One attempt to reach the payment provider, and what we heard back.
class PaymentTry < ApplicationRecord
  belongs_to :order

  def readonly?
    persisted?
  end
end
