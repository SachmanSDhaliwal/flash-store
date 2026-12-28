require "test_helper"

class RaceTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  teardown do
    RaceLane.delete_all
    Race.delete_all
  end

  test "only the shop without the lock sells more than it has" do
    race = Race.start!
    race.run(between_buyers: 0, before_writing: 0.002)

    without_lock, with_lock = race.lanes.order(:locked).to_a
    assert_operator without_lock.sold, :>, Race::STOCK
    assert_equal [ Race::STOCK, 0 ], [ with_lock.sold, with_lock.stock ]
    assert_not race.running?
  end
end
