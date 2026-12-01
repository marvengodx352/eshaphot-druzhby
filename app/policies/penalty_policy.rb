class PenaltyPolicy < ApplicationPolicy
  def show?
    crew_member?(record.crew_id) && (owner?(record.user_id) || crew_captain?(record.crew_id))
  end

  def approve?
    crew_captain?(record.crew_id) && record.crew.module_enabled?("penalties") && record.assigned?
  end

  def accept?
    owner?(record.user_id) && crew_member?(record.crew_id) && record.assigned? && record.approved_at.present?
  end
end
