class CrewMessagesController < ApplicationController
  PAGE_SIZE = 40

  before_action :require_browser_format
  before_action :authenticate_user!
  before_action :find_crew
  after_action :verify_authorized
  after_action :verify_policy_scoped, only: :feed

  rate_limit to: 30, within: 1.minute, only: :create, by: -> { current_user.id }

  def index
    @message = @crew.crew_messages.build(user: current_user)
  end

  def feed
    @page = params[:page].to_s.to_i.clamp(1, 1000)
    messages = policy_scope(CrewMessage).where(crew: @crew).includes(:user)
      .order(created_at: :desc, id: :desc).offset((@page - 1) * PAGE_SIZE).limit(PAGE_SIZE + 1).to_a
    @has_older = messages.length > PAGE_SIZE && @page < 1000
    @messages = messages.first(PAGE_SIZE).reverse
  end

  def create
    fields = params[:crew_message]
    return head :unprocessable_content unless request.media_type == "application/x-www-form-urlencoded" &&
      fields.is_a?(ActionController::Parameters) && fields.keys == [ "body" ] && fields[:body].is_a?(String)

    @message = authorize @crew.crew_messages.build(user: current_user, body: fields[:body].strip)
    if @message.save
      redirect_to crew_messages_path(@crew), status: :see_other
    else
      render :index, status: :unprocessable_content
    end
  end

  private

  def find_crew
    @crew = authorize policy_scope(Crew).find(params[:crew_id]), :show?
  end
end
