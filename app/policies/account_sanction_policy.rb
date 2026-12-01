class AccountSanctionPolicy < ApplicationPolicy
  def index?
    platform_admin?
  end

  def create?
    report = record.report
    platform_admin? && report&.reportable_type == "User" && report.status_resolved? &&
      report.subject_id == record.user_id && record.user&.kept? &&
      ![ report.reporter_id, record.user_id ].include?(user.id)
  end

  def review?
    platform_admin? && record.user_id != user.id
  end

  def appeal?
    owner?(record.user_id) && record.appealable?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none unless active_user?
      return scope.all if user.platform_admin?

      scope.where(user_id: user.id)
    end
  end
end
