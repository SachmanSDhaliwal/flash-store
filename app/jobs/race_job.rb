class RaceJob < ApplicationJob
  def perform(race)
    race.run
  end
end
