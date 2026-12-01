class CrewInvitePolicy < ApplicationPolicy
  def accept?
    active_user?
  end
end
