class BetPlacement
  def initialize(bet)
    @bet = bet
  end

  def call
    @bet.sos_event.with_lock do
      yield if block_given?
      reserve_points
    end
  end

  private

  def reserve_points
    @bet.funded_at = Time.current
    return false unless @bet.valid?

    account = PointAccount.open_for!(@bet.user)
    account.with_lock do
      if account.balance < @bet.amount
        @bet.errors.add(:amount, :insufficient_points)
        next false
      end

      @bet.save!
      account.record!(kind: :stake, amount: -@bet.amount, bet: @bet)
      @bet.sos_event.sos_event_participants.find_or_create_by!(user: @bet.user, role: :bettor)
      true
    end
  end
end
