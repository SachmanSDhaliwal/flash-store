class StoreController < ApplicationController
  def show
    # Each visit needs a new checkout key, so the browser must not reuse this page.
    response.headers["Cache-Control"] = "no-store"
    @product = Product.includes(:variants).first
    @checkout_key = SecureRandom.uuid
  end
end
