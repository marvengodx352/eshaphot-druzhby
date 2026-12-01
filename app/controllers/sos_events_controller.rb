class SosEventsController < ApplicationController
  FORM_FIELDS = %i[status location_coarse alias_trait alias_location alias_codename memo].freeze
  FORM_FIELD_NAMES = FORM_FIELDS.map(&:to_s).freeze
  PAGE_SIZE = 50

  before_action :require_browser_format
  before_action :authenticate_user!
  before_action :find_crew
  before_action :find_event, only: %i[show edit update archive]
  before_action :reject_unsupported_payload, only: %i[create update]
  after_action :verify_policy_scoped, only: :index
  after_action :verify_authorized

  def index
    @archive = params[:archive] == "1"
    events = policy_scope(SosEvent).where(crew: @crew)
    events = @archive ? events.where(initiator: current_user).where.not(archived_at: nil) : events.in_feed
    @page = params[:page].to_s.to_i.clamp(1, 1000)
    @events = events.order(occurred_at: :desc, id: :desc).offset((@page - 1) * PAGE_SIZE).limit(PAGE_SIZE + 1).to_a
    @has_next = @events.size > PAGE_SIZE && @page < 1000
    @events = @events.first(PAGE_SIZE)
  end

  def show
    authorize @event
  end

  def new
    @event = authorize @crew.sos_events.build(initiator: current_user), :create?
  end

  def create
    @event = authorize @crew.sos_events.build(initiator: current_user, occurred_at: Time.current)
    @event.assign_attributes(event_params)

    if @event.save
      redirect_to crew_sos_event_path(@crew, @event), status: :see_other, notice: "SOS сохранён."
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
    authorize @event, :update?
  end

  def update
    saved = @event.with_lock do
      authorize @event
      @event.update(event_params)
    end

    if saved
      redirect_to crew_sos_event_path(@crew, @event), status: :see_other, notice: "SOS обновлён."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def archive
    @event.with_lock do
      authorize @event
      @event.update!(archived_at: Time.current) unless @event.archived_at
    end

    redirect_to crew_sos_events_path(@crew, archive: "1"), status: :see_other, notice: "SOS перемещён в личный архив."
  end

  private

  def find_crew
    @crew = authorize policy_scope(Crew).find(params[:crew_id]), :show?
  end

  def find_event
    @event = policy_scope(SosEvent).where(crew: @crew).find(params[:id])
  end

  def reject_unsupported_payload
    fields = params[:sos_event]
    return head :unprocessable_content unless request.media_type == "application/x-www-form-urlencoded" &&
      fields.is_a?(ActionController::Parameters)

    head :unprocessable_content unless fields.each_pair.all? { |key, value| FORM_FIELD_NAMES.include?(key) && value.is_a?(String) }
  end

  def event_params
    params.expect(sos_event: FORM_FIELDS)
  end
end
