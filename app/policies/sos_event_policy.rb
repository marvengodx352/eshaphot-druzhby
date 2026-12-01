class SosEventPolicy < ApplicationPolicy
  def show?
    crew_member?(record.crew_id) && record.within_retention? && record.hidden_at.nil? &&
      (record.archived_at.nil? || owner?(record.initiator_id)) && !record.reports.blocking.exists?
  end

  def create?
    owner?(record.initiator_id) && crew_member?(record.crew_id)
  end

  def update?
    archive? && record.ethics_vetoed_at.nil?
  end

  def archive?
    show? && owner?(record.initiator_id)
  end

  def interact?
    show? && record.archived_at.nil?
  end

  def open_honor_court?
    record.crew.module_enabled?("honor_court") && interact?
  end

  def finalize_bets?
    owner?(record.initiator_id) && interact? && record.betting_result.nil? &&
      record.available_betting_results.any? && record.bets.funded.unsettled.exists?
  end

  def report?
    crew_member?(record.crew_id) && record.within_retention? && record.hidden_at.nil? && record.archived_at.nil? &&
      !record.reports.status_resolved.exists?
  end

  def moderate?
    record.archived_at.nil? && (platform_admin? || crew_moderator?(record.crew_id))
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none unless active_user?

      visible = scope.within_retention.visible_to_members.where(crew_id: member_crew_ids)
      visible.where(archived_at: nil).or(visible.where(initiator_id: user.id))
    end
  end
end
