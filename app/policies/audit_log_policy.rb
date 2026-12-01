class AuditLogPolicy < ApplicationPolicy
  def show?
    platform_admin?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      active_user? && user.platform_admin? ? scope.all : scope.none
    end
  end
end
