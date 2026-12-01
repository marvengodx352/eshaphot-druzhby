class PointAccountPolicy < ApplicationPolicy
  def show?
    owner?(record.user_id)
  end
end
