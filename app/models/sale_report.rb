# Counts what happened in the sale and checks that our rules held.
#
# This is the one place that reads the provider's records. It stands in for the
# statement a real provider would send us, and it never changes anything.
class SaleReport
  ITEMS = Product::MOCK_STOCK.values.sum
  STATUSES = %w[held pending paid refunding refunded failed expired]

  attr_reader :stock, :counts

  def initialize
    # One snapshot, so the numbers agree even while a sale is running.
    Order.transaction(isolation: Order.connection.transaction_open? ? nil : :repeatable_read) do
      @stock = Variant.sum(:stock)
      @orders = Order.pluck(:id, :status)
      @charged = ProviderCharge.where(status: "paid").pluck(:idempotency_key)
      @provider_cash = ProviderCharge.where(status: "paid").sum(:amount_cents) - ProviderRefund.sum(:amount_cents)
      @ledger_cash = LedgerEntry.where(account: "cash").sum("debit_cents - credit_cents")
      @balanced = LedgerEntry.balanced?
    end
    @counts = STATUSES.index_with { |status| @orders.count { |_, s| s == status } }
  end

  # Every order that is holding or has bought an item.
  def items_taken
    @orders.size - counts["failed"] - counts["expired"]
  end

  def unfinished
    counts["pending"] + counts["refunding"]
  end

  # One status for each of the 100 items, for drawing them on the page.
  def pieces
    taken = %w[paid refunded refunding pending held].flat_map { |status| [ status ] * counts[status] }
    (taken + [ "stock" ] * stock).first(ITEMS)
  end

  # Each check is :ok, :broken, or :waiting for the worker to finish some orders.
  def checks
    {
      "Never sold more than #{ITEMS}" => result(items_taken + stock == ITEMS && stock >= 0),
      "Nobody was charged twice or by mistake" => result(charges_correct?),
      "The ledger balances" => result(@balanced),
      "The ledger matches the payment provider" => ledger_matches_provider
    }
  end

  private

  def result(passed)
    passed ? :ok : :broken
  end

  def charges_correct?
    keys = @orders.group_by(&:last).transform_values { |orders| orders.map { |id, _| "order-#{id}" } }
    must_be_charged = keys.values_at("paid", "refunding", "refunded").compact.flatten
    may_be_charged = must_be_charged + keys.fetch("pending", [])

    @charged.uniq.size == @charged.size && (must_be_charged - @charged).empty? && (@charged - may_be_charged).empty?
  end

  def ledger_matches_provider
    return :ok if @ledger_cash == @provider_cash

    unfinished > 0 ? :waiting : :broken
  end
end
