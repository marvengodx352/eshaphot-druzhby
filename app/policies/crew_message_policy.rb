class CrewMessagePolicy < ApplicationPolicy
  def create?
    owner?(record.user_id) && crew_member?(record.crew_id)
  end

  def report?
    crew_member?(record.crew_id) && record.within_retention? && !record.reports.status_resolved.exists?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none unless active_user?

      scope.visible_in_chat.where(crew_id: member_crew_ids)
    end
  end
end
