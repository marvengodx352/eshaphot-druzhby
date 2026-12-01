class SosEvent < ApplicationRecord
  RETENTION = 90.days
  HONOR_COURT_DURATION = 24.hours
  TRAITS = [ "человек в шарфе", "человек с рюкзаком", "человек в очках", "человек в яркой одежде" ].freeze
  ALIAS_LOCATIONS = [ "у стойки", "у входа", "в зале", "на прогулке" ].freeze
  CODENAMES = %w[Пельмень Гусь Пончик Сырник Тост].freeze
  COARSE_LOCATIONS = [ "Бар или кафе", "Публичное мероприятие", "Парк или сквер", "Район встречи" ].freeze
  BETTING_RESULTS_BY_STATUS = {
    "approached" => %w[will_approach weather_smalltalk].freeze,
    "success" => %w[will_approach].freeze,
    "rejected" => %w[will_be_rejected].freeze,
    "bailed" => %w[will_bail].freeze
  }.freeze

  belongs_to :crew
  belongs_to :initiator, class_name: "User", inverse_of: :initiated_sos_events

  has_many :sos_event_participants
  has_many :participants, through: :sos_event_participants, source: :user
  has_many :bets
  has_many :honor_votes
  has_many :penalties
  has_many :shame_map_entries
  has_many :reports, as: :reportable

  enum :status, {
    planned: "planned", approached: "approached", rejected: "rejected", success: "success", bailed: "bailed"
  }, validate: true

  scope :visible_to_members, -> { where(hidden_at: nil).where.not(id: Report.blocking_target_ids(name)) }
  scope :in_feed, -> { visible_to_members.where(archived_at: nil) }
  scope :within_retention, -> { where("created_at > ?", RETENTION.ago) }
  scope :expired, -> { where(created_at: ..RETENTION.ago) }

  validates :location_coarse, presence: true, length: { maximum: 80 }
  validates :memo, length: { maximum: 280 }
  validates :alias_trait, :alias_location, presence: true, length: { maximum: 64 }
  validates :alias_codename, presence: true, length: { maximum: 32 }
  validates :occurred_at, presence: true
  validates :location_coarse, inclusion: { in: COARSE_LOCATIONS }, if: :will_save_change_to_location_coarse?
  validates :alias_trait, inclusion: { in: TRAITS }, if: :will_save_change_to_alias_trait?
  validates :alias_location, inclusion: { in: ALIAS_LOCATIONS }, if: :will_save_change_to_alias_location?
  validates :alias_codename, inclusion: { in: CODENAMES }, if: :will_save_change_to_alias_codename?
  validate :alias_data_is_an_object
  validate :memo_is_allowed, if: :will_save_change_to_memo?
  validate :betting_result_matches_status

  before_save :close_betting_on_progress
  after_create :add_initiator_participant
  before_destroy :refund_open_bets

  def alias_label
    return unless TRAITS.include?(alias_trait) && ALIAS_LOCATIONS.include?(alias_location) && CODENAMES.include?(alias_codename)

    [ alias_trait, alias_location, alias_codename ].join(" + ")
  end

  def safe_memo
    memo if SosTextFilter.allowed?(memo)
  end

  def safe_location
    location_coarse if COARSE_LOCATIONS.include?(location_coarse)
  end

  def within_retention?
    created_at && created_at > RETENTION.ago
  end

  def honor_court_open?
    honor_court_opened_at && honor_court_opened_at > HONOR_COURT_DURATION.ago && archived_at.nil?
  end

  def available_betting_results
    BETTING_RESULTS_BY_STATUS.fetch(status, [])
  end

  private

  def close_betting_on_progress
    self.betting_closed_at ||= Time.current unless planned?
  end

  def betting_result_matches_status
    if betting_result && !available_betting_results.include?(betting_result)
      errors.add(:status, :incompatible_betting_result)
    end
  end

  def refund_open_bets
    BetSettlement.new(self).refund!
  end

  def alias_data_is_an_object
    errors.add(:alias_data, :invalid) unless alias_data.is_a?(Hash)
  end

  def memo_is_allowed
    errors.add(:memo, :unsafe_text) unless SosTextFilter.allowed?(memo)
  end

  def add_initiator_participant
    sos_event_participants.create!(user: initiator, role: :initiator)
  end
end
