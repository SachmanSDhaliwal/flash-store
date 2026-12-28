# One size of a product. Each size has its own stock number and its own lock, so
# someone buying an M never waits for someone buying an L.
class Variant < ApplicationRecord
  HOLD_TIME = 5.minutes

  belongs_to :product
  has_many :orders

  # Sets one item aside for a few minutes and returns the held order.
  # Returns nil if this size is sold out.
  #
  # The checkout key comes from the page the buyer loaded. If we have seen it
  # before, this is a repeat click, so they get the order they already have.
  def reserve(buyer_name: nil, checkout_key: SecureRandom.uuid)
    with_lock do
      existing_order = Order.find_by(checkout_key: checkout_key)

      if existing_order
        existing_order
      elsif stock > 0
        update!(stock: stock - 1)
        orders.create!(buyer_name: buyer_name, price_cents: product.price_cents,
          checkout_key: checkout_key, held_until: HOLD_TIME.from_now)
      end
    end
  rescue ActiveRecord::RecordNotUnique
    # The same page asked for two sizes at the same moment. The first one wins.
    Order.find_by!(checkout_key: checkout_key)
  end
end
