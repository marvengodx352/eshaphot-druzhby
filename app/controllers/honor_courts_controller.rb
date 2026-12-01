class HonorCourtsController < ApplicationController
  before_action :require_browser_format
  before_action :authenticate_user!
  before_action :find_event
  after_action :verify_authorized

  def create
    @event.with_lock do
      authorize @event, :open_honor_court?
      HonorCourt.new(@event).open!
    end
    redirect_to crew_sos_event_path(@crew, @event), status: :see_other, notice: "Суд чести открыт."
  end

  def vote
    fields = params[:honor_vote]
    unless request.media_type == "application/x-www-form-urlencoded" && fields.is_a?(ActionController::Parameters) &&
        fields.each_pair.all? { |key, value| key.in?(%w[verdict comment]) && value.is_a?(String) }
      skip_authorization
      return head :unprocessable_content
    end

    fields = params.expect(honor_vote: %i[verdict comment])
    @vote = @event.honor_votes.build(user: current_user, verdict: fields[:verdict], comment: fields[:comment])
    saved = @event.with_lock do
      authorize @vote, :create?
      HonorCourt.new(@event).record(@vote)
    end

    if saved && @vote.ethics_report_reason
      redirect_to crew_sos_events_path(@crew), status: :see_other, notice: "Этическое вето принято. Материал передан на рассмотрение."
    elsif saved
      redirect_to crew_sos_event_path(@crew, @event), status: :see_other, notice: "Голос принят."
    else
      render "sos_events/show", status: :unprocessable_content
    end
  end

  private

  def find_event
    @crew = policy_scope(Crew).find(params[:crew_id])
    @event = policy_scope(SosEvent).where(crew: @crew).find(params[:sos_event_id])
  end
end
