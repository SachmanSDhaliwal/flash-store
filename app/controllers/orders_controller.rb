class OrdersController < ApplicationController
  UUID = /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/

  before_action :find_order, except: :create

  # Holds one item, then sends the shopper to its checkout page.
  def create
    variant = Variant.find_by(id: params[:variant_id])
    return redirect_to root_path, alert: "Please choose a size." if variant.nil?

    checkout_key = params[:checkout_key].to_s
    return redirect_to root_path, alert: "Please try again." unless checkout_key.match?(UUID)

    order = variant.reserve(checkout_key: checkout_key)
    return redirect_to root_path, alert: "Sorry, size #{variant.size} just sold out." if order.nil?

    redirect_to order_path(order)
  end

  # The checkout page while the item is held, and the order's status afterwards.
  def show
    @order.release_hold_if_expired
  end

  def pay
    if @order.status == "held"
      @order.assign_attributes(params.expect(order: [ :buyer_name, :email ]))
      return render :show, status: :unprocessable_entity unless @order.save(context: :checkout)
    end

    PayOrderJob.perform_later(@order, test_card) if @order.start_payment
    redirect_to order_path(@order)
  end

  def release
    @order.release_hold
    redirect_to root_path
  end

  def refund
    RefundOrderJob.perform_later(@order) if @order.start_refund
    redirect_to order_path(@order)
  end

  private

  def find_order
    return head :not_found unless params[:token].match?(UUID)

    @order = Order.find_by!(token: params[:token])
  end

  def test_card
    FakePaymentProvider::TEST_CARDS.key?(params[:test_card]) ? params[:test_card] : "works"
  end
end
