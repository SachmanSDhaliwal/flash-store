# One line in the ledger. Every money movement is written as two lines.
class LedgerEntry < ApplicationRecord
  belongs_to :order

  # Writes both lines, or neither if something goes wrong.
  def self.record!(order:, kind:, debit:, credit:)
    transaction do
      create!(order: order, kind: kind, account: debit, debit_cents: order.price_cents)
      create!(order: order, kind: kind, account: credit, credit_cents: order.price_cents)
    end
  end

  def self.balanced?
    sum(:debit_cents) == sum(:credit_cents)
  end

  # Saved lines are history, so Rails will not change or delete them.
  def readonly?
    persisted?
  end
end
