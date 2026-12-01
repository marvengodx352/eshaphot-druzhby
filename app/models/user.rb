class User < ApplicationRecord
  include Discard::Model

  devise :database_authenticatable, :registerable, :validatable

  AVATARS = { "pelmen" => "🥟", "goose" => "🪿", "pigeon" => "🐦", "mushroom" => "🍄" }.freeze
  MAX_PASSWORD_BYTES = 72

  enum :role, { user: "user", platform_admin: "platform_admin" }, validate: true

  has_many :captained_crews, class_name: "Crew", foreign_key: :captain_id, inverse_of: :captain
  has_many :crew_memberships, inverse_of: :user
  has_many :crews, through: :crew_memberships
  has_one :dating_preference, inverse_of: :user
  has_many :initiated_sos_events, class_name: "SosEvent", foreign_key: :initiator_id, inverse_of: :initiator
  has_many :sos_event_participants
  has_many :bets
  has_one :point_account, inverse_of: :user
  has_many :honor_votes
  has_many :penalties
  has_many :user_achievements
  has_many :achievements, through: :user_achievements
  has_many :submitted_reports, class_name: "Report", foreign_key: :reporter_id, inverse_of: :reporter
  has_many :account_sanctions
  has_many :notifications

  normalizes :nickname, with: ->(nickname) { nickname.strip }

  validates :nickname, presence: true, length: { maximum: 32 }
  validates :avatar_key, inclusion: { in: AVATARS.keys }
  validates :email, length: { maximum: 254 }
  validates :profile_status, length: { maximum: 120 }
  validates :age_confirmed_at, :rules_accepted_at, presence: true
  validates :rules_version, presence: true, length: { maximum: 32 }
  validate :password_fits_bcrypt
  after_create :open_point_account

  def active_for_authentication?
    super && kept? && banned_at.nil?
  end

  def valid_password?(password)
    password.is_a?(String) && password.bytesize <= MAX_PASSWORD_BYTES && super
  end

  def authenticatable_salt
    salt = super
    return salt unless salt && session_version.positive?

    "#{salt}:#{session_version}"
  end

  private

  def open_point_account
    PointAccount.open_for!(self)
  end

  def password_fits_bcrypt
    errors.add(:password, :too_many_bytes) if password && password.bytesize > MAX_PASSWORD_BYTES
  end
end
