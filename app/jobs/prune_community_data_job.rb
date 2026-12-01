class PruneCommunityDataJob < ApplicationJob
  queue_as :default

  def perform
    CrewMessage.expired.in_batches(of: 500).delete_all
    cutoff = 180.days.ago
    [ ModerationAction, AuditLog ].each do |model|
      model.where(created_at: ..cutoff).in_batches(of: 500).delete_all
    end
  end
end
