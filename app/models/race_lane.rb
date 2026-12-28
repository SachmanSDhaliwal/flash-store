# One of the two shops in a Race.
class RaceLane < ApplicationRecord
  belongs_to :race

  # Both shops run the same steps. The lock is the only difference.
  def sell(pause)
    if locked?
      with_lock { sell_one(pause) }
    else
      sell_one(pause)
    end
  end

  def oversold
    [ sold - Race::STOCK, 0 ].max
  end

  private

  def sell_one(pause)
    return unless stock > 0

    sleep pause
    update!(stock: stock - 1)
    self.class.where(id: id).update_all("sold = sold + 1")
  end
end
