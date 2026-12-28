require "test_helper"

class PagesTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  test "the product page offers sizes in stock and disables the rest" do
    get root_path

    assert_response :success
    assert_select "h1", "Last One"
    assert_select "input[type=radio]:not([disabled])", 1
    assert_select "input[type=radio][disabled]", 1
    assert_select ".size small", "Only 1 left"
  end

  test "the product page works with nothing for sale" do
    Variant.delete_all
    Product.delete_all
    get root_path

    assert_response :success
  end

  test "a shopper can hold, pay for and refund a hoodie" do
    hold
    follow_redirect!
    assert_select "h1", "Checkout"
    assert_select "[data-countdown-seconds-value]"

    pay "works"
    follow_redirect!
    assert_select "h1", "Confirming your payment…"
    assert_select "[data-controller=refresh]"

    perform_enqueued_jobs
    get order_path(order)
    assert_select "h1", "You got one!"
    assert_equal [ "Ana", "ana@example.com" ], [ order.buyer_name, order.email ]

    perform_enqueued_jobs { post refund_order_path(order) }
    get order_path(order)
    assert_select "h1", "You've been refunded"
    assert LedgerEntry.balanced?
  end

  test "a declined card puts the hoodie back" do
    hold
    perform_enqueued_jobs { pay "declined" }
    get order_path(order)

    assert_select "h1", "Your card was declined"
    assert_equal 1, variants(:medium).reload.stock
  end

  test "a lost connection is sorted out by the worker, with one charge" do
    hold
    perform_enqueued_jobs { pay "no_reply" }
    assert_equal "pending", order.status

    travel(2.minutes) { ResolveStuckOrdersJob.perform_now(FakePaymentProvider.new([ :paid ])) }

    assert_equal "paid", order.reload.status
    assert_equal 1, ProviderCharge.count

    get order_path(order)
    assert_select ".history li", 4
    assert_select ".history .try-no_answer", 3
    assert_select ".history li:last-child small", /not charged again/
  end

  test "the race page starts one race at a time" do
    get race_path
    assert_select ".lane", 2

    assert_enqueued_jobs(1, only: RaceJob) { 2.times { post race_path } }
    follow_redirect!
    assert_select "button[disabled]", "Selling…"
  end

  test "paying twice charges once" do
    hold
    perform_enqueued_jobs { 2.times { pay "works" } }

    assert_equal 1, ProviderCharge.count
  end

  test "a missing name or bad email is explained, and nothing is charged" do
    hold
    pay "works", buyer_name: " ", email: "nope"

    assert_response :unprocessable_entity
    assert_select ".message p", 2
    assert_equal "held", order.status
    assert_no_enqueued_jobs
  end

  test "opening the page after time runs out ends the hold" do
    hold
    travel 6.minutes do
      get order_path(order)
      assert_select "h1", "Your hold ended"

      pay "works"
      assert_no_enqueued_jobs
    end
    assert_equal 1, variants(:medium).reload.stock
  end

  test "giving up puts the hoodie back" do
    hold
    post release_order_path(order)

    assert_equal "expired", order.reload.status
    assert_equal 1, variants(:medium).reload.stock
  end

  test "a sold out shopper is told so" do
    hold
    hold
    follow_redirect!

    assert_select ".message", /just sold out/
    assert_equal 1, Order.count
  end

  test "submitting the same page twice gives one order" do
    get root_path
    key = css_select("input[name=checkout_key]").first["value"]

    2.times { hold key: key }

    assert_redirected_to order_path(order)
    assert_equal 1, Order.count
  end

  test "a missing size or a made-up key is refused" do
    hold size: nil
    hold key: "banana"

    assert_equal 0, Order.count
  end

  test "an order cannot be found by its number or a wrong address" do
    hold

    get "/orders/#{order.id}"
    assert_response :not_found
    get "/orders/#{SecureRandom.uuid}"
    assert_response :not_found
  end

  test "the dashboard shows the counts, four checks and latest orders" do
    hold
    get dashboard_path

    assert_response :success
    assert_select ".checks li", 4
    assert_select "td", order.number
  end

  private

  def hold(size: variants(:medium).id, key: SecureRandom.uuid)
    post orders_path, params: { variant_id: size, checkout_key: key }
  end

  def pay(card, buyer_name: "Ana", email: "ana@example.com")
    post pay_order_path(order), params: { order: { buyer_name: buyer_name, email: email }, test_card: card }
  end

  def order
    Order.last
  end
end
