class HonorCourt
  def initialize(event)
    @event = event
  end

  def open!
    return if @event.honor_court_opened_at

    now = Time.current
    @event.update!(honor_court_opened_at: now, betting_closed_at: @event.betting_closed_at || now)
    @event.crew.users.kept.where(banned_at: nil).find_each do |user|
      Notification.create!(user: user, notifiable: @event, kind: :honor_court_started)
    end
  end

  def record(vote)
    return false unless vote.save

    @event.sos_event_participants.find_or_create_by!(user: vote.user, role: :voter)
    if vote.ethics_report_reason
      now = Time.current
      @event.update!(archived_at: now, ethics_vetoed_at: now)
      Report.create!(crew: @event.crew, reporter: vote.user, subject: @event.initiator, reportable: @event.initiator,
        honor_vote: vote, reason: vote.ethics_report_reason)
    end
    true
  end
end
