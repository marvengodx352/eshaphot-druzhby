class WeeklyDrawJob < ApplicationJob
  queue_as :default

  def perform
    WeeklyDraw.where(week_starts_on: WeeklyDraw.week_of, drawn_at: nil).find_each(&:draw!)
  end
end
