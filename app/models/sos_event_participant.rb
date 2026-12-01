class SosEventParticipant < ApplicationRecord
  belongs_to :sos_event
  belongs_to :user

  enum :role, { initiator: "initiator", bettor: "bettor", voter: "voter", witness: "witness" }, validate: true

  validates :role, uniqueness: { scope: %i[sos_event_id user_id] }
end
