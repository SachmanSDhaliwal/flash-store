class RacesController < ApplicationController
  def show
    @race = Race.includes(:lanes).last
  end

  def create
    RaceJob.perform_later(Race.start!) unless Race.last&.running?
    redirect_to race_path
  end
end
