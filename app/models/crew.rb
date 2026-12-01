class Crew < ApplicationRecord
  MODULES = %w[betting honor_court shame_map penalties].freeze
  PENALTY_RULES = %w[hot_dog_costume consent_toast meme_nickname].freeze

  belongs_to :captain, class_name: "User", inverse_of: :captained_crews
  has_many :crew_memberships, inverse_of: :crew
  has_many :users, through: :crew_memberships
  has_many :crew_invites
  has_many :weekly_draws
  has_many :sos_events
  has_many :crew_messages
  has_many :penalties
  has_many :achievements
  has_many :shame_map_entries

  normalizes :name, with: ->(name) { name.strip }

  validates :name, presence: true, length: { maximum: 80 }
  validates :motto, length: { maximum: 160 }
  validates :max_members, numericality: { only_integer: true, in: 1..12 }
  validate :settings_are_an_object

  after_create :create_captain_membership
  before_update :check_capacity, if: :will_save_change_to_max_members?

  def module_enabled?(name)
    settings[name] == true
  end

  def penalty_rule_keys
    PENALTY_RULES & Array(settings["penalty_rule_keys"])
  end

  private

  def settings_are_an_object
    errors.add(:settings, :invalid) unless settings.is_a?(Hash)
  end

  def create_captain_membership
    crew_memberships.create!(user: captain, role: :captain)
  end

  def check_capacity
    locked_crew = Crew.lock.find(id)
    return if locked_crew.crew_memberships.count <= max_members

    errors.add(:max_members, :below_membership_count)
    throw :abort
  end
end
