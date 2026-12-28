require "test_helper"

class LedgerEntryTest < ActiveSupport::TestCase
  setup { @order = variants(:medium).reserve(buyer_name: "Ana") }

  test "a sale and its refund balance and cancel out" do
    record_sale
    LedgerEntry.record!(order: @order, kind: "refund", debit: "sales", credit: "cash")

    cash = LedgerEntry.where(account: "cash")
    assert_equal 4, LedgerEntry.count
    assert LedgerEntry.balanced?
    assert_equal 0, cash.sum(:debit_cents) - cash.sum(:credit_cents)
  end

  test "a missing line is noticed" do
    LedgerEntry.create!(order: @order, kind: "sale", account: "cash", debit_cents: 5000)

    assert_not LedgerEntry.balanced?
  end

  test "the same sale cannot be written twice" do
    record_sale

    assert_raises(ActiveRecord::RecordNotUnique) { record_sale }
    assert_equal 2, LedgerEntry.count
  end

  test "saved lines cannot be changed or deleted" do
    record_sale
    line = LedgerEntry.first

    assert_raises(ActiveRecord::ReadOnlyRecord) { line.update!(debit_cents: 1) }
    assert_raises(ActiveRecord::ReadOnlyRecord) { line.destroy! }
  end

  private

  def record_sale
    LedgerEntry.record!(order: @order, kind: "sale", debit: "cash", credit: "sales")
  end
end
