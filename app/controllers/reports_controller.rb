class ReportsController < ApplicationController
  before_action :require_browser_format
  before_action :authenticate_user!
  before_action :find_report, except: :index
  after_action :verify_policy_scoped, only: :index
  after_action :verify_authorized, except: :index

  def index
    related = policy_scope(Report)
    @submitted = related.where(reporter: current_user).order(created_at: :desc).limit(50)
    @decisions = related.where(subject: current_user).where.not(resolved_at: nil).order(resolved_at: :desc).limit(50)
  end

  def show
    authorize @report
  end

  def appeal
    authorize @report, :request_appeal?
    applied = ReportReview.new(@report, current_user).apply("appeal")
    if applied
      redirect_to @report, status: :see_other, notice: "Апелляция отправлена администратору платформы."
    else
      redirect_to @report, status: :see_other, alert: "Решение уже изменилось."
    end
  end

  private

  def find_report
    @report = policy_scope(Report).find(params[:id])
  end
end
