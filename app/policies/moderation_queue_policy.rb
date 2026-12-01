class ModerationQueuePolicy < ApplicationPolicy
  def show?
    platform_admin? || (active_user? && user.crew_memberships.where(role: %i[captain moderator]).exists?)
  end
end
