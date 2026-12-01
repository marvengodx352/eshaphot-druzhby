class CrewPolicy < ApplicationPolicy
  def show?
    crew_member?(record.id)
  end

  def create?
    active_user? && record.captain_id == user.id
  end

  def update?
    crew_captain?(record.id)
  end

  alias_method :invite?, :update?

  def moderate?
    crew_moderator?(record.id)
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none unless active_user?

      scope.where(id: member_crew_ids)
    end
  end
end
