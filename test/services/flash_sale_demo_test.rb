require "test_helper"

class FlashSaleDemoTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  teardown do
    [ LedgerEntry, PaymentTry, ProviderCharge, ProviderRefund, Order, Variant, Product ].each(&:delete_all)
  end

  test "the demo sells exactly 100 items and every check passes" do
    report = FlashSaleDemo.new(delay: 0, output: StringIO.new).run

    assert_equal 0, report.stock
    assert_equal 90, report.counts["paid"]
    assert_equal 10, report.counts["refunded"]
    assert_equal 0, report.unfinished
    assert_equal [ :ok ], report.checks.values.uniq
  end
end
