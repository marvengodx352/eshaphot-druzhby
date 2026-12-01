class Report < ApplicationRecord
  REPORTABLE_TYPES = %w[SosEvent User CrewMessage].freeze
  CONTENT_TYPES = %w[SosEvent CrewMessage].freeze
  PURGE_REASONS = %w[deanon hidden_recording intimate_data].freeze

  belongs_to :reporter, class_name: "User", inverse_of: :submitted_reports
  belongs_to :reportable, polymorphic: true, optional: true
  belongs_to :crew, optional: true
  belongs_to :subject, class_name: "User", optional: true
  belongs_to :honor_vote, optional: true
  belongs_to :resolved_by, class_name: "User", optional: true
  has_many :account_sanctions

  enum :reason, {
    deanon: "deanon", harassment: "harassment", toxicity: "toxicity", hidden_recording: "hidden_recording",
    intimate_data: "intimate_data", other: "other"
  }, validate: true, prefix: true

  scope :pending, -> { where(status: %i[open under_review]) }
  scope :blocking, -> { where.not(status: :dismissed) }
  scope :pending_appeal, -> { where.not(appealed_at: nil).where(appeal_resolved_at: nil) }
  enum :status, {
    open: "open", under_review: "under_review", resolved: "resolved", dismissed: "dismissed"
  }, validate: true, prefix: true

  validates :reportable_type, inclusion: { in: REPORTABLE_TYPES }
  validates :reportable_id, presence: true
  validates :resolved_at, presence: true, if: -> { status_resolved? || status_dismissed? }
  validate :reportable_exists, on: :create

  def self.blocking_target_ids(type)
    blocking.where(reportable_type: type).select(:reportable_id)
  end

  def appeal_pending?
    appealed_at.present? && appeal_resolved_at.nil?
  end

  def purge_required?
    reportable_type.in?(CONTENT_TYPES) && reason.in?(PURGE_REASONS)
  end

  private

  def reportable_exists
    return unless reportable_type.in?(REPORTABLE_TYPES)

    errors.add(:reportable, :blank) unless reportable_type.safe_constantize && reportable
  end
end
