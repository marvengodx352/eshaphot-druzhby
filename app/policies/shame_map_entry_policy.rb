class ShameMapEntryPolicy < ApplicationPolicy
  def show?
    return false unless record.crew && record.sos_event&.crew_id == record.crew_id

    record.crew.module_enabled?("shame_map") && SosEventPolicy.new(user, record.sos_event).interact?
  end
end
