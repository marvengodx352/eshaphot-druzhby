class WeeklyDrawPolicy < ApplicationPolicy
  def respond?
    owner?(record.selected_user_id) && crew_member?(record.crew_id)
  end
end
