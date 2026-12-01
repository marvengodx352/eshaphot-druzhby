class SettleBetsJob < ApplicationJob
  queue_as :default

  def perform
    decided_reports = Report.status_resolved.where(reportable_type: "SosEvent").select(:reportable_id)
    due = SosEvent.where("betting_result IS NOT NULL OR archived_at IS NOT NULL OR hidden_at IS NOT NULL OR created_at <= ?", SosEvent::RETENTION.ago)
      .or(SosEvent.where(id: decided_reports))

    due.where(id: Bet.funded.unsettled.select(:sos_event_id)).find_each do |event|
      BetSettlement.new(event).call
    rescue ActiveRecord::RecordNotFound
      raise if SosEvent.exists?(event.id)
    end
  end
end
