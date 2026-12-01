class NotificationPolicy < ApplicationPolicy
  def show?
    owner?(record.user_id)
  end

  alias_method :mark_read?, :show?

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none unless active_user?

      scope.where(user_id: user.id)
    end
  end
end
