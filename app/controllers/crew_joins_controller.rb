class CrewJoinsController < ApplicationController
  before_action :require_browser_format
  before_action :authenticate_user!, only: :accept
  after_action :verify_authorized, only: :accept

  rate_limit to: 20, within: 3.minutes, only: :create

  def show
    return unless pending_invite_id

    @invite = CrewInvite.available.find_by(id: pending_invite_id)
    unless @invite
      clear_pending_invite
      flash.now[:alert] = unavailable_message
    end
  end

  def create
    code = params[:invite_code]
    invite = CrewInvite.find_available_by_code(code.strip) if code.is_a?(String)
    if invite
      session[:pending_crew_invite_id] = invite.id
      redirect_to join_path, status: :see_other
    else
      clear_pending_invite
      flash.now[:alert] = unavailable_message
      render :show, status: :unprocessable_content
    end
  end

  def accept
    invite = CrewInvite.find_by(id: pending_invite_id)
    unless invite
      skip_authorization
      return redirect_with_unavailable_invite
    end

    authorize invite
    membership = invite.redeem!(current_user)
    if membership.persisted?
      clear_pending_invite
      redirect_to invite.crew, status: :see_other, notice: "Вы в экипаже."
    else
      redirect_to join_path, status: :see_other, alert: "В экипаже пока нет свободных мест."
    end
  rescue CrewInvite::Unavailable
    redirect_with_unavailable_invite
  end

  private

  def pending_invite_id
    session[:pending_crew_invite_id]
  end

  def clear_pending_invite
    session.delete(:pending_crew_invite_id)
  end

  def redirect_with_unavailable_invite
    clear_pending_invite
    redirect_to join_path, status: :see_other, alert: unavailable_message
  end

  def unavailable_message
    "Приглашение недействительно, истекло или уже использовано."
  end
end
