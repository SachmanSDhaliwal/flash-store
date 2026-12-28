# Runs the whole demo: 500 buyers, 100 items, and a very unreliable provider.
class FlashSaleDemo
  BUYERS = 500
  AT_ONCE = 20
  REFUNDS = 10
  MAX_ROUNDS = 30
  ROUGH_MIX = [ :paid ] * 4 + [ :declined ] + [ :request_lost ] * 2 + [ :reply_lost ] * 3

  def initialize(delay: 0.2, output: $stdout)
    @delay = delay
    @output = output
  end

  # Rails can reuse the results of earlier queries. Other threads are changing the
  # data here, so "uncached" makes sure we always read it fresh.
  def run
    ActiveRecord::Base.uncached { run_sale }
  end

  private

  def run_sale
    reset
    @output.puts "#{BUYERS} buyers want #{SaleReport::ITEMS} items. Half of all payment tries time out."

    # A declined card puts an item back, so buyers who missed out try again.
    repeat_until(-> { sold_out? && settled? }) do
      rush(buyers_without_an_item) { |name| buy(name) }
      show "After the rush"
      run_worker
    end

    rush(Order.where(status: "paid").limit(REFUNDS).ids) { |id| Order.find(id).refund_with(provider) }
    show "After #{REFUNDS} refund requests"
    repeat_until(-> { settled? }) { run_worker }
    SaleReport.new
  end

  # Gives up with an error if something is wrong, so the demo can never hang.
  def repeat_until(done)
    MAX_ROUNDS.times do
      return if done.call
      yield
    end
    raise "The demo did not finish after #{MAX_ROUNDS} rounds." unless done.call
  end

  def sold_out?
    SaleReport.new.stock == 0
  end

  def settled?
    SaleReport.new.unfinished == 0
  end

  # Deletes every order, so this must never run on a real store.
  def reset
    raise "The demo deletes all orders, so it cannot run in production." if Rails.env.production?

    [ LedgerEntry, PaymentTry, ProviderCharge, ProviderRefund, Order, Variant, Product ].each(&:delete_all)
    Product.create_mock!
  end

  def buyers_without_an_item
    names = (1..BUYERS).map { |n| "Buyer #{n}" }
    names - Order.where.not(status: "failed").pluck(:buyer_name)
  end

  # Each buyer picks any size that still looks available. It may sell out first.
  def buy(name)
    variant = Variant.where(stock: 1..).sample
    variant&.reserve(buyer_name: name)&.pay_with(provider)
  end

  def run_worker
    return if settled?

    ResolveStuckOrdersJob.perform_now(provider, stuck_after: 0.seconds)
    show "After the worker"
  end

  def provider
    FakePaymentProvider.new(mix: ROUGH_MIX, delay: @delay)
  end

  # Runs the block once per item, with 20 running at a time.
  def rush(items)
    waiting = Queue.new
    items.each { |item| waiting << item }
    waiting.close

    AT_ONCE.times.map do
      Thread.new do
        while (item = waiting.pop)
          yield item
        end
      ensure
        ActiveRecord::Base.connection_handler.clear_active_connections!
      end
    end.each(&:join)
  end

  def show(title)
    report = SaleReport.new
    @output.puts "", title, "  stock #{report.stock}, " + report.counts.map { |status, n| "#{status} #{n}" }.join(", ")
    report.checks.each { |name, state| @output.puts "  [#{state}] #{name}" }
  end
end
