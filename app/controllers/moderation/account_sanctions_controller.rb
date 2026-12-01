module Moderation
  class AccountSanctionsController < ApplicationController
    PAGE_SIZE = 50

    before_action :require_browser_format
    before_action :authenticate_user!
    after_action :verify_authorized

    def index
      authorize AccountSanction
      @appeals = params[:view] == "appeals"
      cases = policy_scope(AccountSanction)
      cases = @appeals ? cases.pending_appeal.order(:appealed_at, :id) : cases.order(created_at: :desc, id: :desc)
      @page = params[:page].to_s.to_i.clamp(1, 1000)
      entries = cases.includes(:user, :report).offset((@page - 1) * PAGE_SIZE).limit(PAGE_SIZE + 1).to_a
      @has_next = entries.size > PAGE_SIZE && @page < 1000
      @sanctions = entries.first(PAGE_SIZE)
    end

    def create
      report = policy_scope(Report).find(params[:report_id])
      target = report.subject || raise(ActiveRecord::RecordNotFound)
      result = target.with_lock do
        report.with_lock do
          sanction = authorize target.account_sanctions.build(report: report, issued_by: current_user,
            kind: params.expect(:kind), reason: report.reason)
          issue(sanction)
        end
      end
      case result
      when :created
        redirect_to report, status: :see_other, notice: "Санкция применена."
      when :existing
        redirect_to report, status: :see_other, alert: "Такая санкция уже применена или рассмотрена."
      else
        head :unprocessable_content
      end
    end

    def update
      sanction = authorize policy_scope(AccountSanction).find(params[:id]), :review?
      if sanction.review(actor: current_user, decision: params.expect(:decision))
        redirect_to moderation_account_sanctions_path, status: :see_other, notice: "Решение сохранено."
      else
        redirect_to moderation_account_sanctions_path, status: :see_other, alert: "Статус санкции уже изменился."
      end
    end

    private

    def issue(sanction)
      return :invalid unless sanction.valid?
      return :existing if sanction.report.account_sanctions.exists?(kind: sanction.kind)
      return :existing if sanction.ban? && sanction.user.banned_at

      sanction.save!
      if sanction.ban?
        user = sanction.user
        user.update!(banned_at: sanction.created_at, session_version: user.session_version + 1)
      end

      action = sanction.ban? ? :ban_user : :warn_user
      ModerationAction.create!(moderator: current_user, target: sanction.user, action_type: action)
      sanction.record_audit!(current_user, "issue")
      :created
    end
  end
end
