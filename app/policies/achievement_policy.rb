class AchievementPolicy < ApplicationPolicy
  def show?
    active_user? && (record.crew_id.nil? || crew_member?(record.crew_id))
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none unless active_user?

      scope.where(crew_id: nil).or(scope.where(crew_id: member_crew_ids))
    end
  end
end
