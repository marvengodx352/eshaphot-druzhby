class BetsController < ApplicationController
  before_action :require_browser_format
  before_action :authenticate_user!
  before_action :find_event
  after_action :verify_authorized

  def create
    fields = params.expect(bet: %i[amount outcome])
    @bet = @event.bets.build(user: current_user, amount: fields[:amount], outcome: fields[:outcome])
    saved = BetPlacement.new(@bet).call { authorize @bet }

    if saved
      redirect_to crew_sos_event_path(@crew, @event), status: :see_other, notice: "Ставка принята."
    else
      render "sos_events/show", status: :unprocessable_content
    end
  end

  def finalize
    outcome = params.expect(:outcome)
    accepted = @event.with_lock do
      authorize @event, :finalize_bets?
      next false unless @event.available_betting_results.include?(outcome)

      @event.update!(betting_result: outcome, betting_closed_at: @event.betting_closed_at || Time.current)
    end

    if accepted
      redirect_to crew_sos_event_path(@crew, @event), status: :see_other, notice: "Исход зафиксирован. Ставки в очереди на расчёт."
    else
      head :unprocessable_content
    end
  end

  private

  def find_event
    @crew = policy_scope(Crew).find(params[:crew_id])
    @event = policy_scope(SosEvent).where(crew: @crew).find(params[:sos_event_id])
  end
end
