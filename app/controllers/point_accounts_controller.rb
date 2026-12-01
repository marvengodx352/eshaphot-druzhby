class PointAccountsController < ApplicationController
  PAGE_SIZE = 30

  before_action :require_browser_format
  before_action :authenticate_user!
  after_action :verify_authorized

  def show
    @account = authorize(current_user.point_account || current_user.build_point_account(balance: PointAccount::OPENING_BALANCE))
    @page = params[:page].to_s.to_i.clamp(1, 1000)
    entries = @account.point_entries.order(created_at: :desc, id: :desc)
      .offset((@page - 1) * PAGE_SIZE).limit(PAGE_SIZE + 1).to_a
    @has_next = entries.size > PAGE_SIZE && @page < 1000
    @entries = entries.first(PAGE_SIZE)
  end
end
