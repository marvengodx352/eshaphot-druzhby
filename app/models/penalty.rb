class Penalty < ApplicationRecord
  belongs_to :crew
  belongs_to :user
  belongs_to :sos_event, optional: true
  belongs_to :approved_by, class_name: "User", optional: true

  enum :status, { assigned: "assigned", completed: "completed", waived: "waived" }, validate: true

  validates :description, presence: true, length: { maximum: 280 }
  validates :approved_at, :accepted_at, presence: true, if: :completed?
  validate :event_in_crew

  private

  def event_in_crew
    errors.add(:sos_event, :invalid) if sos_event && sos_event.crew_id != crew_id
  end
end
