class WeeklyDrawEntry < ApplicationRecord
  belongs_to :weekly_draw, inverse_of: :entries
  belongs_to :user
end
