class ReportPolicy < ApplicationPolicy
  def show?
    owner?(record.reporter_id) || owner?(record.subject_id) || review?
  end

  def create?
    return false unless owner?(record.reporter_id)

    case record.reportable_type
    when "SosEvent"
      event = record.reportable
      event.present? && record.crew_id == event.crew_id && SosEventPolicy.new(user, event).report?
    when "CrewMessage"
      message = record.reportable
      message.present? && record.crew_id == message.crew_id && CrewMessagePolicy.new(user, message).report?
    when "User"
      record.reportable_id != user.id && crew_member?(record.crew_id) &&
        CrewMembership.exists?(user_id: record.reportable_id, crew_id: record.crew_id)
    else
      false
    end
  end

  def review?
    platform_admin? || (record.reportable_type.in?(Report::CONTENT_TYPES) && crew_moderator?(record.crew_id))
  end

  def start_review?
    review? && !owner?(record.reporter_id) && !owner?(record.subject_id)
  end

  def decide?
    start_review? && (!record.purge_required? || platform_admin?)
  end

  def request_appeal?
    owner?(record.subject_id) && record.status_resolved? && record.appealed_at.nil?
  end

  def decide_appeal?
    platform_admin? && start_review?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none unless active_user?
      related_cases = scope.where(reporter_id: user.id).or(scope.where(subject_id: user.id))
      related_cases.or(reviewable)
    end

    def reviewable
      return scope.none unless active_user?
      return scope.all if user.platform_admin?

      scope.where(reportable_type: Report::CONTENT_TYPES, crew_id: moderated_crew_ids)
    end
  end
end
