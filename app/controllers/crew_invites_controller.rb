class CrewInvitesController < ApplicationController
  before_action :require_browser_format
  before_action :authenticate_user!
  before_action :authorize_crew
  after_action :verify_authorized

  def index
    @invites = @crew.crew_invites.available.order(created_at: :desc)
    issued = session[:issued_crew_invite]
    return unless issued && issued["crew_id"] == @crew.id

    session.delete(:issued_crew_invite)
    if @invites.exists?(issued["id"])
      @issued_code = issued["code"]
      @issued_url = join_url(anchor: @issued_code)
    end
  end

  def create
    invite = @crew.crew_invites.build(issued_by: current_user)
    code = invite.issue
    session[:issued_crew_invite] = { "crew_id" => @crew.id, "id" => invite.id, "code" => code }

    redirect_to crew_invites_path(@crew), status: :see_other
  end

  def destroy
    @crew.crew_invites.find(params[:id]).revoke!
    redirect_to crew_invites_path(@crew), status: :see_other
  end

  private

  def authorize_crew
    @crew = authorize policy_scope(Crew).find(params[:crew_id]), :invite?
  end
end
