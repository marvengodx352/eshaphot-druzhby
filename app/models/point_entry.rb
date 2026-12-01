class PointEntry < ApplicationRecord
  belongs_to :point_account, inverse_of: :point_entries
  belongs_to :bet, optional: true

  enum :kind, { opening: "opening", stake: "stake", payout: "payout", refund: "refund" }, validate: true

  def readonly?
    persisted? || super
  end
end
