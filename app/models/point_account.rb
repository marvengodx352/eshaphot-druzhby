class PointAccount < ApplicationRecord
  OPENING_BALANCE = 100

  belongs_to :user, inverse_of: :point_account
  has_many :point_entries, inverse_of: :point_account

  def self.open_for!(user)
    transaction do
      account = find_by(user: user) || create_or_find_by!(user: user)
      account.with_lock do
        account.record!(kind: :opening, amount: OPENING_BALANCE) unless account.point_entries.opening.exists?
      end
      account
    end
  end

  def record!(kind:, amount:, bet: nil)
    with_lock do
      next_balance = balance + amount
      raise ActiveRecord::RecordInvalid, self if next_balance.negative?

      update!(balance: next_balance)
      point_entries.create!(kind: kind, amount: amount, balance_after: next_balance, bet: bet)
    end
  end
end
