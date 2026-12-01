class Notification < ApplicationRecord
  belongs_to :user
  belongs_to :notifiable, polymorphic: true, optional: true

  enum :kind, {
    weekly_draw: "weekly_draw", bet_settled: "bet_settled", honor_court_started: "honor_court_started",
    penalty_assigned: "penalty_assigned", report_resolved: "report_resolved", alias_renamed: "alias_renamed"
  }, validate: true

  validates :notifiable_id, :notifiable_type, presence: true
  scope :unread, -> { where(read_at: nil) }
end
