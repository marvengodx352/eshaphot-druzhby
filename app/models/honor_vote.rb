class HonorVote < ApplicationRecord
  ETHICS_REPORT_REASONS = {
    "deanon_attempt" => "deanon", "harassment" => "harassment", "consent_violation" => "harassment"
  }.freeze

  belongs_to :sos_event
  belongs_to :user

  enum :verdict, {
    respectful: "respectful", cringe: "cringe", deanon_attempt: "deanon_attempt", harassment: "harassment",
    consent_violation: "consent_violation"
  }, validate: true

  validates :user_id, uniqueness: { scope: :sos_event_id }
  validates :comment, length: { maximum: 280 }
  validate :comment_is_allowed

  def ethics_report_reason
    ETHICS_REPORT_REASONS[verdict]
  end

  private

  def comment_is_allowed
    errors.add(:comment, :unsafe_text) unless SosTextFilter.allowed?(comment)
  end
end
