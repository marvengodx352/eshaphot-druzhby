class AccountSanctionsController < ApplicationController
  before_action :require_browser_format
  before_action :authenticate_user!
  after_action :verify_policy_scoped, only: :index
  after_action :verify_authorized, only: :appeal

  def index
    @sanctions = policy_scope(AccountSanction).where(user: current_user).order(created_at: :desc).limit(50)
  end

  def appeal
    sanction = authorize policy_scope(AccountSanction).find(params[:id])
    if sanction.request_appeal(user_id: current_user.id)
      redirect_to account_sanctions_path, status: :see_other, notice: "Апелляция отправлена."
    else
      redirect_to account_sanctions_path, status: :see_other, alert: "Статус санкции уже изменился."
    end
  end
end
