require "rails_helper"

RSpec.describe "Чат и модерация", type: :request do
  let(:password) { "test password with spaces" }
  let(:captain) { create_user("captain") }
  let(:author) { create_user("author") }
  let(:reporter) { create_user("reporter") }
  let(:second_reporter) { create_user("second") }
  let(:outsider) { create_user("outsider") }
  let(:admin) { create_user("admin", role: :platform_admin) }
  let(:crew) { Crew.create!(name: "Экипаж", captain: captain) }
  let(:body) { "Привет! Увидимся вечером?" }
  let(:message) { crew.crew_messages.create!(user: author, body: body) }

  before do
    [ author, reporter, second_reporter ].each { |user| crew.crew_memberships.create!(user: user) }
  end

  def create_user(name, role: :user)
    User.create!(email: "#{name}@example.invalid", nickname: name, avatar_key: "pelmen", password: password,
      age_confirmed_at: Time.current, rules_accepted_at: Time.current, rules_version: RegistrationGate::RULES_VERSION, role: role)
  end

  def log_in(user)
    delete destroy_user_session_path
    post user_session_path, params: { user: { email: user.email, password: password } }
  end

  def file_report(kind, target, reason)
    post crew_report_path(crew, kind: kind, target_id: target.id), params: { report: { reason: reason } }
  end

  def decide(report, decision)
    patch moderation_report_path(report), params: { decision: decision }
  end

  it "изолирует чат и отклоняет PII, ссылки и вложения" do
    log_in(outsider)
    get feed_crew_messages_path(crew)
    expect(response).to have_http_status(:not_found)
    post crew_messages_path(crew), params: { crew_message: { body: body } }
    expect(response).to have_http_status(:not_found)

    log_in(author)
    get crew_messages_path(crew)
    expect(response.body).to include("Чат экипажа")
    [ "Привет, Александр!", "@pseudonym", "https://example.invalid", "000 000 0000" ].each do |unsafe|
      post crew_messages_path(crew), params: { crew_message: { body: unsafe } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).not_to include(unsafe)
    end

    upload = Rack::Test::UploadedFile.new(StringIO.new("test"), "image/png", original_filename: "test.png")
    post crew_messages_path(crew), params: { crew_message: { body: body, photo: upload } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(crew.crew_messages).to be_empty

    post crew_messages_path(crew), params: { crew_message: { body: body } }
    expect(response).to redirect_to(crew_messages_path(crew))
    get feed_crew_messages_path(crew)
    expect(response.body).to include(body)
    expect(response.body).not_to include(author.email)
  end

  it "скрывает сообщение до отклонения всех открытых жалоб" do
    log_in(reporter)
    get crew_new_report_path(crew, kind: "message", target_id: message.id)
    expect(response).to have_http_status(:ok)
    file_report("message", message, "toxicity")
    first = reporter.submitted_reports.sole
    expect(response).to redirect_to(report_path(first))
    file_report("message", message, "other")
    expect(reporter.submitted_reports.count).to eq(1)

    get feed_crew_messages_path(crew)
    expect(response.body).not_to include(body)
    log_in(second_reporter)
    file_report("message", message, "other")
    second = second_reporter.submitted_reports.sole

    log_in(captain)
    get moderation_reports_path
    expect(response.body).to include("Травля или токсичность", "Другое нарушение")
    decide(first, "start")
    expect(first.reload).to be_status_under_review
    decide(first, "dismiss")
    get feed_crew_messages_path(crew)
    expect(response.body).not_to include(body)
    decide(second, "dismiss")
    get feed_crew_messages_path(crew)
    expect(response.body).to include(body)
  end

  it "даёт автору апелляцию и ограничивает её решение платформой" do
    log_in(reporter)
    file_report("message", message, "toxicity")
    report = reporter.submitted_reports.sole

    log_in(captain)
    decide(report, "confirm")
    expect(report.reload).to be_status_resolved
    expect(ModerationAction.sole).to be_hide_message

    log_in(author)
    get report_path(report)
    expect(response.body).to include("Подать апелляцию")
    expect(response.body).not_to include(reporter.nickname, body)
    post appeal_report_path(report)
    expect(report.reload).to be_appeal_pending

    log_in(captain)
    decide(report, "overturn")
    expect(response).to have_http_status(:not_found)
    get moderation_audit_logs_path
    expect(response).to have_http_status(:not_found)

    log_in(admin)
    get moderation_reports_path(view: "appeals")
    expect(response.body).to include("Апелляции", "Травля или токсичность")
    decide(report, "overturn")
    expect(report.reload).to be_status_dismissed
    expect(report.appeal_overturned).to be(true)
    get moderation_audit_logs_path
    expect(response.body).to include("Апелляция удовлетворена")
    expect(AuditLog.order(:created_at).last.change_data).to eq("from" => "resolved", "to" => "dismissed")
    expect(Notification.where(user: [ author, reporter ], kind: :report_resolved).count).to eq(4)

    log_in(author)
    get feed_crew_messages_path(crew)
    expect(response.body).to include(body)
  end

  it "скрывает SOS и оставляет удаление спорных данных администратору платформы" do
    event = crew.sos_events.create!(initiator: author, occurred_at: Time.current, location_coarse: SosEvent::COARSE_LOCATIONS.first,
      alias_trait: SosEvent::TRAITS.first, alias_location: SosEvent::ALIAS_LOCATIONS.first, alias_codename: SosEvent::CODENAMES.first)
    log_in(reporter)
    file_report("sos", event, "deanon")
    report = reporter.submitted_reports.sole
    get crew_sos_event_path(crew, event)
    expect(response).to have_http_status(:not_found)

    log_in(captain)
    decide(report, "confirm")
    expect(response).to have_http_status(:not_found)
    expect(SosEvent.exists?(event.id)).to be(true)

    log_in(admin)
    decide(report, "confirm")
    expect(report.reload).to be_status_resolved
    expect(SosEvent.exists?(event.id)).to be(false)
    expect(ModerationAction.sole).to be_delete_data
  end

  it "принимает жалобы на участника и оставляет их только платформе" do
    log_in(reporter)
    file_report("member", author, "harassment")
    report = reporter.submitted_reports.sole
    log_in(captain)
    get report_path(report)
    expect(response).to have_http_status(:not_found)
    log_in(admin)
    get report_path(report)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(author.nickname)
    expect(response.body).not_to include(author.email)
  end

  it "удаляет просроченный чат и аудит с разными сроками хранения" do
    message.update!(created_at: 91.days.ago)
    old_log = AuditLog.create!(action: "report.dismiss", auditable: message, created_at: 181.days.ago)
    recent_log = AuditLog.create!(action: "report.start", auditable: message, created_at: 179.days.ago)

    PruneCommunityDataJob.perform_now

    expect(CrewMessage.exists?(message.id)).to be(false)
    expect(AuditLog.exists?(old_log.id)).to be(false)
    expect(AuditLog.exists?(recent_log.id)).to be(true)
  end
end
