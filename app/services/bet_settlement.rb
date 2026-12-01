class BetSettlement
  def initialize(event)
    @event = event
  end

  def call
    @event.with_lock do
      if canceled?
        settle(refund: true)
      elsif @event.betting_result && !@event.honor_court_open? && !@event.reports.pending.exists?
        settle(refund: false)
      end
    end
  end

  def refund!
    @event.with_lock { settle(refund: true) }
  end

  private

  def canceled?
    @event.archived_at || @event.hidden_at || !@event.within_retention? || @event.reports.status_resolved.exists?
  end

  def settle(refund:)
    bets = @event.bets.funded.unsettled.order(:user_id).to_a
    return if bets.empty?

    winners = bets.select { |bet| bet.outcome == @event.betting_result } unless refund
    refund ||= winners.empty?
    payouts = refund ? bets.to_h { |bet| [ bet.id, bet.amount ] } : pool_payouts(bets, winners)
    accounts = PointAccount.where(user_id: bets.map(&:user_id)).order(:user_id).lock.index_by(&:user_id)
    settled_at = Time.current

    bets.each do |bet|
      account = accounts.fetch(bet.user_id)
      payout = payouts.fetch(bet.id, 0)
      kind = refund ? :refunded : (payout.positive? ? :won : :lost)
      if payout.positive?
        account.record!(kind: refund ? :refund : :payout, amount: payout, bet: bet)
      end
      bet.update!(settlement_kind: kind, payout: payout, settled_at: settled_at)
      Notification.create!(user_id: bet.user_id, notifiable: account, kind: :bet_settled)
    end
  end

  def pool_payouts(bets, winners)
    pot = bets.sum(&:amount)
    winning_stakes = winners.sum(&:amount)
    ranked = winners.map do |bet|
      payout, remainder = (pot * bet.amount).divmod(winning_stakes)
      [ bet.id, payout, remainder ]
    end.sort_by { |id, _, remainder| [ -remainder, id ] }

    extra = pot - ranked.sum { |_, payout, _| payout }
    ranked.each_with_index.to_h { |(id, payout, _), index| [ id, payout + (index < extra ? 1 : 0) ] }
  end
end
