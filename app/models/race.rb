# Sends the same rush of buyers to two small pretend shops: one that locks the stock
# and one that does not. It is only for showing the difference. The real checkout is
# in Variant and Order, and never uses this code.
class Race < ApplicationRecord
  BUYERS = 500
  STOCK = 100
  AT_ONCE = 8

  has_many :lanes, class_name: "RaceLane"

  def self.start!
    transaction do
      create!.tap { |race| [ false, true ].each { |locked| race.lanes.create!(locked: locked, stock: STOCK) } }
    end
  end

  # A race that has not finished after a minute was interrupted.
  def running?
    finished_at.nil? && created_at.after?(1.minute.ago)
  end

  # Both pauses are in seconds and are the same for both shops. The first spreads the
  # buyers out so people can watch. The second is the time between reading the stock
  # and writing it back, made longer than usual so the problem is easy to see.
  def run(between_buyers: 0.1, before_writing: 0.02)
    lanes.ids.flat_map { |lane_id| send_buyers(lane_id, between_buyers, before_writing) }.each(&:join)
    update!(finished_at: Time.current)
  end

  private

  def send_buyers(lane_id, between_buyers, before_writing)
    buyers = Queue.new
    BUYERS.times { |n| buyers << n }
    buyers.close

    AT_ONCE.times.map do
      Thread.new do
        while buyers.pop
          sleep between_buyers
          ActiveRecord::Base.connection_pool.with_connection { RaceLane.find(lane_id).sell(before_writing) }
        end
      end
    end
  end
end
