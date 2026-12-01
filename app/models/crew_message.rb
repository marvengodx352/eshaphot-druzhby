class CrewMessage < ApplicationRecord
  RETENTION = 90.days

  belongs_to :crew
  belongs_to :user
  has_many :reports, as: :reportable

  scope :within_retention, -> { where("crew_messages.created_at > ?", RETENTION.ago) }
  scope :expired, -> { where(created_at: ..RETENTION.ago) }
  scope :visible_in_chat, -> { within_retention.where.not(id: Report.blocking_target_ids(name)) }

  validates :body, presence: true, length: { maximum: 280 }
  validate :body_is_allowed

  def safe_body
    body if SosTextFilter.allowed?(body, chat: true)
  end

  def within_retention?
    created_at && created_at > RETENTION.ago
  end

  private

  def body_is_allowed
    errors.add(:body, :unsafe_text) unless SosTextFilter.allowed?(body, chat: true)
  end
end
