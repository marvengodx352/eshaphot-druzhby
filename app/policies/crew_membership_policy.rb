class CrewMembershipPolicy < ApplicationPolicy
  def show?
    crew_member?(record.crew_id)
  end

  def change_role?
    crew_captain?(record.crew_id) && !record.captain?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none unless active_user?

      scope.where(crew_id: member_crew_ids)
    end
  end
end
