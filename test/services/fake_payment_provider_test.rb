require "test_helper"

class FakePaymentProviderTest < ActiveSupport::TestCase
  test "a payment can be paid or declined" do
    provider = FakePaymentProvider.new([ :paid, :declined ])

    assert_equal "paid", charge(provider, "order-1").status
    assert_equal "declined", charge(provider, "order-2").status
  end

  test "when the request is lost, the buyer is not charged" do
    provider = FakePaymentProvider.new([ :request_lost ])

    assert_raises(FakePaymentProvider::Timeout) { charge(provider, "order-1") }
    assert_equal 0, ProviderCharge.count
  end

  test "when the reply is lost, the buyer was charged" do
    provider = FakePaymentProvider.new([ :reply_lost ])

    assert_raises(FakePaymentProvider::Timeout) { charge(provider, "order-1") }
    assert_equal 1, ProviderCharge.where(status: "paid").count
  end

  test "retrying with the same key does not charge twice" do
    provider = FakePaymentProvider.new([ :reply_lost, :paid ])

    assert_raises(FakePaymentProvider::Timeout) { charge(provider, "order-1") }
    assert_equal FakePaymentProvider::Reply.new(status: "paid", repeat: true), charge(provider, "order-1")
    assert_equal 1, ProviderCharge.count
  end

  test "retrying with a different key charges twice" do
    provider = FakePaymentProvider.new([ :reply_lost, :paid ])

    assert_raises(FakePaymentProvider::Timeout) { charge(provider, "order-1-first-try") }
    assert_equal FakePaymentProvider::Reply.new(status: "paid", repeat: false), charge(provider, "order-1-second-try")
    assert_equal 2, ProviderCharge.count
  end

  private

  def charge(provider, key)
    provider.charge(idempotency_key: key, amount_cents: 5000)
  end
end
