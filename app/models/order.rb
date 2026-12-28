# An order moves through these statuses:
#
#   held -> pending -> paid -> refunding -> refunded
#     \-> expired  \-> failed
#
# "held" means nobody has tried to charge the buyer, so it is safe to expire.
# "pending" means we may have charged them, so it must never expire.
class Order < ApplicationRecord
  PROVIDER_TRIES = 3

  belongs_to :variant
  has_one :product, through: :variant
  has_many :payment_tries

  # Used in the order's web address, so that nobody can guess someone else's.
  attribute :token, default: -> { SecureRandom.uuid }

  validates :buyer_name, presence: true, length: { maximum: 100 }, on: :checkout
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP, message: "needs to look like name@example.com" }, on: :checkout

  def to_param
    token
  end

  def number
    format("FS-%04d", id)
  end

  # From here on we may charge the buyer. Does nothing if the hold has run out.
  def start_payment
    with_lock do
      update!(status: "pending") if status == "held" && held_until.future?
    end
  end

  # Charges the buyer and records the result. If every try times out, the order
  # stays pending, because we do not know whether the buyer was charged.
  def pay_with(provider, made_by: "checkout")
    start_payment
    return unless status == "pending"

    result = with_retries("payment", made_by) do
      provider.charge(idempotency_key: "order-#{id}", amount_cents: price_cents)
    end

    case result
    when "paid" then mark_paid
    when "declined" then mark_failed
    end
  end

  # Puts the item back on sale if the buyer has not started to pay.
  def release_hold
    with_lock do
      if status == "held"
        update!(status: "expired")
        put_item_back
      end
    end
  end

  def release_hold_if_expired
    release_hold if held_until.past?
  end

  def start_refund
    with_lock do
      update!(status: "refunding") if status == "paid"
    end
  end

  # Gives the buyer their money back. If every try times out, the order stays
  # "refunding" until the worker finishes it.
  def refund_with(provider, made_by: "checkout")
    start_refund
    return unless status == "refunding"

    result = with_retries("refund", made_by) do
      provider.refund(idempotency_key: "refund-#{id}", amount_cents: price_cents)
    end

    mark_refunded if result == "refunded"
  end

  private

  # Runs the block again after a timeout. This is safe only because every try
  # uses the same key. Writes down each try. Returns nil if every try times out.
  def with_retries(kind, made_by)
    PROVIDER_TRIES.times do
      reply = yield
      payment_tries.create!(kind: kind, made_by: made_by, result: reply.status, repeat: reply.repeat)
      return reply.status
    rescue FakePaymentProvider::Timeout
      payment_tries.create!(kind: kind, made_by: made_by, result: "no_answer")
    end
    nil
  end

  # The status and the ledger lines are saved together, or not at all.
  def mark_paid
    with_lock do
      if status == "pending"
        update!(status: "paid")
        LedgerEntry.record!(order: self, kind: "sale", debit: "cash", credit: "sales")
      end
    end
  end

  # Checking the status under the lock means the item goes back only once.
  def mark_failed
    with_lock do
      if status == "pending"
        update!(status: "failed")
        put_item_back
      end
    end
  end

  def mark_refunded
    with_lock do
      if status == "refunding"
        update!(status: "refunded")
        LedgerEntry.record!(order: self, kind: "refund", debit: "sales", credit: "cash")
      end
    end
  end

  def put_item_back
    variant.with_lock { variant.update!(stock: variant.stock + 1) }
  end
end
