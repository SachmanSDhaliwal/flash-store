# Pretends to be an outside payment company, including the ways one goes wrong.
class FakePaymentProvider
  # No reply came back. The buyer may or may not have been charged.
  class Timeout < StandardError; end

  # "repeat" is true when the provider had already handled this key, so it did
  # nothing new. Real providers say this too.
  Reply = Data.define(:status, :repeat)

  # Out of 10 calls, on average: 7 work, 1 is declined, 2 time out.
  USUAL_MIX = [ :paid ] * 7 + [ :declined, :request_lost, :reply_lost ]

  # The pretend cards on the checkout page, and what happens with each one.
  TEST_CARDS = {
    "works" => [ :paid ],
    "declined" => [ :declined ],
    "no_reply" => [ :reply_lost ] * 3
  }

  def self.for_card(name)
    new(TEST_CARDS.fetch(name), delay: Rails.configuration.x.payment_delay)
  end

  # Tests can pass a list such as [ :reply_lost, :paid ] to choose what happens.
  # The demo uses a rougher mix, and a delay in seconds to act like a real network.
  def initialize(script = [], mix: USUAL_MIX, delay: 0)
    @script = script.dup
    @mix = mix
    @delay = delay
  end

  # Replies "paid" or "declined", or raises Timeout.
  def charge(idempotency_key:, amount_cents:)
    event = next_event
    raise Timeout if event == :request_lost

    charge = ProviderCharge.find_or_create_by!(idempotency_key: idempotency_key) do |new_charge|
      new_charge.amount_cents = amount_cents
      new_charge.status = event == :declined ? "declined" : "paid"
    end
    raise Timeout if event == :reply_lost

    Reply.new(status: charge.status, repeat: !charge.previously_new_record?)
  end

  # Replies "refunded", or raises Timeout. Refunds are never declined here.
  def refund(idempotency_key:, amount_cents:)
    event = next_event
    raise Timeout if event == :request_lost

    refund = ProviderRefund.find_or_create_by!(idempotency_key: idempotency_key) do |new_refund|
      new_refund.amount_cents = amount_cents
    end
    raise Timeout if event == :reply_lost

    Reply.new(status: "refunded", repeat: !refund.previously_new_record?)
  end

  private

  def next_event
    sleep @delay
    @script.shift || @mix.sample
  end
end
