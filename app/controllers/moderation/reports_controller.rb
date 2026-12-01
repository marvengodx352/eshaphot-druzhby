module Moderation
  class ReportsController < ApplicationController
    PAGE_SIZE = 50
    COMMAND_POLICIES = {
      "start" => :start_review?, "confirm" => :decide?, "dismiss" => :decide?,
      "uphold" => :decide_appeal?, "overturn" => :decide_appeal?
    }.freeze

    before_action :require_browser_format
    before_action :authenticate_user!
    after_action :verify_authorized

    def index
      authorize :moderation_queue, :show?
      cases = ReportPolicy::Scope.new(current_user, Report.all).reviewable
      @appeals = params[:view] == "appeals" && current_user.platform_admin?
      cases = @appeals ? cases.pending_appeal.order(:appealed_at, :id) : cases.pending.order(:created_at, :id)
      @page = params[:page].to_s.to_i.clamp(1, 1000)
      reports = cases.offset((@page - 1) * PAGE_SIZE).limit(PAGE_SIZE + 1).to_a
      @has_next = reports.size > PAGE_SIZE && @page < 1000
      @reports = reports.first(PAGE_SIZE)
    end

    def update
      report = policy_scope(Report).find(params[:id])
      command = params.expect(:decision)
      permission = COMMAND_POLICIES[command]
      unless permission
        skip_authorization
        return head :unprocessable_content
      end

      authorize report, permission
      applied = ReportReview.new(report, current_user).apply(command)
      if applied
        redirect_to report, status: :see_other, notice: "Решение сохранено."
      else
        redirect_to report, status: :see_other, alert: "Статус жалобы уже изменился."
      end
    end
  end
end
