class HonorVotePolicy < ApplicationPolicy
  def create?
    return false unless owner?(record.user_id) && record.sos_event

    event = record.sos_event
    event.initiator_id != user.id && event.honor_court_open? &&
      event.crew.module_enabled?("honor_court") && SosEventPolicy.new(user, event).interact?
  end
end
