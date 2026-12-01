class CrewReportsController < ApplicationController
  before_action :require_browser_format
  before_action :authenticate_user!
  before_action :find_target
  after_action :verify_authorized

  rate_limit to: 12, within: 10.minutes, only: :create

  def new
    authorize @report, :create?
  end

  def create
    @report.reason = params.expect(report: [ :reason ])[:reason]
    saved = @target.with_lock do
      authorize @report
      prior = Report.pending.find_by(reporter: current_user, reportable: @target)
      if prior
        @report = prior
        true
      else
        @report.save
      end
    end

    if saved
      redirect_to @report, status: :see_other, notice: "Жалоба принята."
    else
      render :new, status: :unprocessable_content
    end
  end

  private

  def find_target
    @crew = policy_scope(Crew).find(params[:crew_id])
    id = params[:target_id]
    @target, subject = case params[:kind]
    when "sos"
      event = @crew.sos_events.within_retention.find(id)
      [ event, event.initiator ]
    when "message"
      message = @crew.crew_messages.within_retention.find(id)
      [ message, message.user ]
    when "member"
      member = @crew.users.kept.find(id)
      [ member, member ]
    else
      raise ActiveRecord::RecordNotFound
    end
    @report = current_user.submitted_reports.build(crew: @crew, reportable: @target, subject: subject)
  end
end
