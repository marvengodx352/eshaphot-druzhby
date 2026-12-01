require "rails_helper"

RSpec.describe "Санкции по аккаунтам", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:password) { "test password with spaces" }
  let(:subject_user) { create_user("subject") }
  let(:captain) { create_user("captain") }
  let(:admin) { create_user("admin", role: :platform_admin) }
  let(:crew) { Crew.create!(name: "Экипаж", captain: captain) }
  let(:report) do
    Report.create!(crew: crew, reporter: captain, subject: subject_user, reportable: subject_user,
      reason: :harassment, status: :resolved, resolved_by: admin, resolved_at: Time.current)
  end

  def create_user(name, role: :user)
    User.create!(email: "#{name}@example.invalid", nickname: name, avatar_key: "pelmen", password: password,
      age_confirmed_at: Time.current, rules_accepted_at: Time.current, rules_version: RegistrationGate::RULES_VERSION, role: role)
  end

  def credentials(user)
    { email: user.email.upcase, password: password }
  end

  def log_in(user)
    delete destroy_user_session_path
    post user_session_path, params: { user: credentials(user) }
  end

  def issue(kind)
    post moderation_report_account_sanctions_path(report), params: { kind: kind }
  end

  def expect_browser_redirect(browser, path)
    expect(browser.response.status).to be_between(300, 399)
    expect(URI.parse(browser.response.location).path).to eq(path)
  end

  it "разрешает администратору единственное предупреждение по подтверждённой жалобе" do
    log_in(captain)
    issue("warning")
    expect(response).to have_http_status(:not_found)

    log_in(admin)
    report.update!(status: :open, resolved_at: nil)
    issue("warning")
    expect(response).to have_http_status(:not_found)
    report.update!(status: :resolved, resolved_at: Time.current)
    get report_path(report)
    expect(response.body).to include("Вынести предупреждение")
    expect do
      2.times { issue("warning") }
    end.to change(AccountSanction, :count).by(1)

    sanction = AccountSanction.sole
    expect(ModerationAction.sole).to be_warn_user
    expect(subject_user.reload.banned_at).to be_nil
    log_in(subject_user)
    get account_sanctions_path
    expect(response.body).to include("Предупреждение")
    post appeal_account_sanction_path(sanction)
    expect(sanction.reload).to be_appeal_pending
  end

  it "отзывает старые сессии и позволяет оспорить бан через изолированный экран" do
    dormant_browser = open_session
    dormant_browser.post user_session_path, params: { user: credentials(subject_user) }
    expect_browser_redirect(dormant_browser, profile_path)
    log_in(admin)
    issue("ban")
    sanction = AccountSanction.sole
    expect(subject_user.reload.banned_at).to be_present
    expect(subject_user.session_version).to eq(1)
    expect(ModerationAction.sole).to be_ban_user

    appeal_browser = open_session
    appeal_browser.post appeal_account_review_path
    expect(sanction.reload.appealed_at).to be_nil
    appeal_browser.post account_review_path, params: { account_review: credentials(subject_user).merge(password: "incorrect") }
    expect(appeal_browser.response).to have_http_status(:unprocessable_content)
    appeal_browser.post account_review_path, params: { account_review: credentials(subject_user) }
    expect_browser_redirect(appeal_browser, account_review_path)
    appeal_browser.follow_redirect!
    expect(appeal_browser.response.body).to include("Блокировка аккаунта", "Подать апелляцию")
    expect(appeal_browser.response.body).not_to include(captain.email, captain.nickname)
    appeal_browser.get crews_path
    expect_browser_redirect(appeal_browser, new_user_session_path)
    appeal_browser.post appeal_account_review_path
    expect(sanction.reload).to be_appeal_pending

    get moderation_account_sanctions_path(view: "appeals")
    expect(response.body).to include("Апелляции по санкциям", subject_user.nickname)
    patch moderation_account_sanction_path(sanction), params: { decision: "lift" }
    expect(sanction.reload.appeal_overturned).to be(true)
    expect(subject_user.reload.banned_at).to be_nil
    dormant_browser.get profile_path
    expect_browser_redirect(dormant_browser, new_user_session_path)
    log_in(subject_user)
    expect(response).to redirect_to(profile_path)
  end

  it "снимает санкцию при отмене исходной жалобы" do
    log_in(admin)
    issue("warning")
    sanction = AccountSanction.sole
    log_in(subject_user)
    post appeal_report_path(report)
    log_in(admin)
    patch moderation_report_path(report), params: { decision: "overturn" }
    expect(sanction.reload.revoked_at).to be_present
    expect(report.reload).to be_status_dismissed
  end

  it "отклоняет апелляцию после истечения ограниченной сессии" do
    log_in(admin)
    issue("ban")
    ban = AccountSanction.ban.sole
    browser = open_session
    browser.post account_review_path, params: { account_review: credentials(subject_user) }
    expect_browser_redirect(browser, account_review_path)

    travel 16.minutes do
      browser.post appeal_account_review_path
      expect(ban.reload.appealed_at).to be_nil
    end
  end
end
