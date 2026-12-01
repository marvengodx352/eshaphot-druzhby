class BetPolicy < ApplicationPolicy
  def create?
    return false unless owner?(record.user_id) && record.sos_event

    event = record.sos_event
    event.initiator_id != user.id && event.planned? && event.betting_closed_at.nil? && event.honor_court_opened_at.nil? &&
      event.crew.module_enabled?("betting") && SosEventPolicy.new(user, event).interact?
  end
end
