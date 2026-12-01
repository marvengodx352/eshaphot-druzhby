class ReportReview
  def initialize(report, actor)
    @report = report
    @actor = actor
  end

  def apply(command)
    Report.transaction do
      target = lock_target
      @report.lock!
      previous_status = @report.status
      next false unless transition(command, target)

      AuditLog.create!(actor: @actor, auditable: @report, action: "report.#{command}",
        change_data: { from: previous_status, to: @report.status })
      notify_people if command.in?(%w[confirm dismiss uphold overturn])
      true
    end
  end

  private

  def lock_target
    target = @report.reportable
    target.class.lock.find_by(id: target.id) if target
  end

  def transition(command, target)
    case command
    when "start"
      return false unless @report.status_open?

      @report.update!(status: :under_review)
    when "confirm", "dismiss"
      return false unless @report.status_open? || @report.status_under_review?

      complete_report(command, target)
    when "appeal"
      return false unless @report.status_resolved? && @report.appealed_at.nil?

      @report.update!(appealed_at: Time.current)
    when "uphold", "overturn"
      return false unless @report.appeal_pending?

      overturn = command == "overturn"
      @report.update!(appeal_resolved_at: Time.current, appeal_overturned: overturn,
        status: overturn ? :dismissed : :resolved)
      if overturn && @report.reportable_type == "User"
        @report.account_sanctions.where(revoked_at: nil).find_each do |sanction|
          sanction.review(actor: @actor, decision: "lift")
        end
      end
      true
    end
  end

  def complete_report(command, target)
    confirmed = command == "confirm"
    @report.update!(status: confirmed ? :resolved : :dismissed, resolved_at: Time.current, resolved_by: @actor)
    return true unless confirmed && target && @report.reportable_type.in?(Report::CONTENT_TYPES)

    if @report.purge_required?
      ModerationAction.create!(moderator: @actor, action_type: :delete_data, target: target)
      target.destroy!
    else
      action = @report.reportable_type == "SosEvent" ? :hide_event : :hide_message
      ModerationAction.create!(moderator: @actor, action_type: action, target: target)
    end
    true
  end

  def notify_people
    [ @report.reporter_id, @report.subject_id ].compact.uniq.each do |recipient_id|
      Notification.create!(user_id: recipient_id, notifiable: @report, kind: :report_resolved)
    end
  end
end
