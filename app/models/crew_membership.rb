class CrewMembership < ApplicationRecord
  belongs_to :crew, inverse_of: :crew_memberships
  belongs_to :user, inverse_of: :crew_memberships

  enum :role, { member: "member", moderator: "moderator", captain: "captain" }, validate: true

  attr_readonly :crew_id, :user_id

  validates :user_id, uniqueness: { scope: :crew_id }
  validate :captain_role_matches_crew

  before_create :check_capacity

  private

  def captain_role_matches_crew
    return unless crew && user_id

    errors.add(:role, :invalid) unless captain? == (crew.captain_id == user_id)
  end

  def check_capacity
    locked_crew = Crew.lock.find(crew_id)
    return if locked_crew.crew_memberships.count < locked_crew.max_members

    errors.add(:crew, :full)
    throw :abort
  end
end
