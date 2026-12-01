class Bet < ApplicationRecord
  MAX_STAKE = 100

  belongs_to :sos_event
  belongs_to :user

  enum :outcome, {
    will_approach: "will_approach", will_be_rejected: "will_be_rejected", will_bail: "will_bail",
    weather_smalltalk: "weather_smalltalk"
  }, validate: true
  enum :settlement_kind, { won: "won", lost: "lost", refunded: "refunded" }, validate: { allow_nil: true }

  scope :funded, -> { where.not(funded_at: nil) }
  scope :unsettled, -> { where(settled_at: nil) }

  validates :user_id, uniqueness: { scope: :sos_event_id }
  validates :amount, numericality: { only_integer: true, greater_than: 0 }
  validates :amount, numericality: { less_than_or_equal_to: MAX_STAKE }, if: :funded_at?
  validates :payout, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :settled_at, presence: true, if: -> { payout&.positive? }
end
