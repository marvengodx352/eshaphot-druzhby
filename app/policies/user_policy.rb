class UserPolicy < ApplicationPolicy
  def show?
    owner?(record.id)
  end

  def manage_platform_access?
    platform_admin? && record.persisted? && record.id != user.id
  end
end
