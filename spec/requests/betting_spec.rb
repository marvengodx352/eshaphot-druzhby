require "rails_helper"

RSpec.describe "Виртуальный тотализатор", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:password) { "test password with spaces" }
  let(:author) { create_user("author") }
  let(:first) { create_user("first") }
  let(:second) { create_user("second") }
  let(:third) { create_user("third") }
  let(:outsider) { create_user("outsider") }
  let(:crew) { Crew.create!(name: "Экипаж", captain: author, settings: { "betting" => true, "honor_court" => true }) }
  let(:event) { create_event }

  before do
    [ first, second, third ].each { |user| crew.crew_memberships.create!(user: user) }
  end

  def create_user(name)
    User.create!(email: "#{name}@example.invalid", nickname: name, avatar_key: "pelmen", password: password,
      age_confirmed_at: Time.current, rules_accepted_at: Time.current, rules_version: RegistrationGate::RULES_VERSION)
  end

  def create_event
    crew.sos_events.create!(initiator: author, occurred_at: Time.current, location_coarse: SosEvent::COARSE_LOCATIONS.first,
      alias_trait: SosEvent::TRAITS.first, alias_location: SosEvent::ALIAS_LOCATIONS.first, alias_codename: SosEvent::CODENAMES.first)
  end

  def log_in(user)
    delete destroy_user_session_path
    post user_session_path, params: { user: { email: user.email, password: password } }
  end

  def place(outcome, amount, on: event)
    post crew_sos_event_bet_path(crew, on), params: { bet: { outcome: outcome, amount: amount } }
  end

  def finalize(outcome)
    post finalize_crew_sos_event_bet_path(crew, event), params: { outcome: outcome }
  end

  it "выдаёт стартовый баланс один раз, проверяет доступ и списывает только доступные баллы" do
    log_in(outsider)
    place("will_bail", 10)
    expect(response).to have_http_status(:not_found)
    log_in(author)
    place("will_bail", 10)
    expect(response).to have_http_status(:not_found)
    log_in(first)

    get point_account_path, params: { user_id: second.id }
    expect(response.body).to include("Стартовые баллы", "100")
    expect(response.body).not_to include(second.nickname, second.email)

    place("will_bail", 60)
    expect(response).to redirect_to(crew_sos_event_path(crew, event))
    follow_redirect!
    expect(response.body).to include("Ваш прогноз", "60 баллов")

    place("will_bail", 10)
    expect(response).to have_http_status(:unprocessable_content)
    place("will_bail", 41, on: create_event)
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("превышает доступный баланс")
    expect(first.point_account.reload.balance).to eq(40)
    expect(first.point_account.point_entries.pluck(:kind)).to contain_exactly("opening", "stake")
  end

  it "делит весь банк пропорционально и переживает повторный расчёт" do
    log_in(first)
    place("will_approach", 10)
    log_in(second)
    place("will_approach", 20)
    log_in(third)
    place("will_be_rejected", 11)
    event.bets.create!(user: author, outcome: :will_approach, amount: 1000)
    SettleBetsJob.perform_now
    expect(event.bets.funded.unsettled.count).to eq(3)

    event.update!(status: :approached)
    log_in(third)
    finalize("will_approach")
    expect(response).to have_http_status(:not_found)
    log_in(author)
    finalize("will_be_rejected")
    expect(response).to have_http_status(:unprocessable_content)
    finalize("will_approach")
    expect(response).to redirect_to(crew_sos_event_path(crew, event))
    expect(event.reload.update(status: :planned)).to be(false)

    expect do
      2.times { SettleBetsJob.perform_now }
    end.to change { Notification.where(kind: :bet_settled).count }.by(3)

    expect(event.bets.find_by!(user: first)).to have_attributes(payout: 14, settlement_kind: "won")
    expect(event.bets.find_by!(user: second)).to have_attributes(payout: 27, settlement_kind: "won")
    expect(event.bets.find_by!(user: third)).to have_attributes(payout: 0, settlement_kind: "lost")
    expect(event.bets.find_by!(user: author)).to have_attributes(funded_at: nil, settled_at: nil)
    expect(PointAccount.where(user: [ first, second, third ]).pluck(:balance)).to contain_exactly(104, 107, 89)
    expect(PointEntry.payout.count).to eq(2)
  end

  it "приостанавливает расчёт на время суда и возвращает ставки после вето" do
    log_in(first)
    place("weather_smalltalk", 25)
    log_in(second)
    post crew_sos_event_honor_court_path(crew, event)
    event.update!(status: :approached)
    log_in(author)
    finalize("weather_smalltalk")
    SettleBetsJob.perform_now
    expect(event.bets.funded.sole.settled_at).to be_nil

    log_in(second)
    post vote_crew_sos_event_honor_court_path(crew, event), params: { honor_vote: { verdict: "harassment" } }
    expect(event.reload.ethics_vetoed_at).to be_present
    SettleBetsJob.perform_now
    expect(event.bets.funded.sole).to have_attributes(payout: 25, settlement_kind: "refunded")
    expect(first.point_account.reload.balance).to eq(100)
  end

  it "при отсутствии победителей возвращает ставки и не открывает торги повторно" do
    log_in(first)
    place("will_approach", 12)
    event.update!(status: :approached)
    event.update!(status: :planned)
    log_in(second)
    place("will_bail", 15)
    expect(response).to have_http_status(:not_found)

    log_in(author)
    event.update!(status: :bailed)
    finalize("will_bail")
    SettleBetsJob.perform_now
    expect(event.bets.sole).to have_attributes(payout: 12, settlement_kind: "refunded")
    expect(first.point_account.reload.balance).to eq(100)
  end

  it "ждёт решения по жалобе, а при удалении SOS сохраняет возврат в журнале" do
    log_in(first)
    place("will_bail", 18)
    event.update!(status: :bailed)
    log_in(author)
    finalize("will_bail")
    report = Report.create!(crew: crew, reporter: second, subject: author, reportable: event, reason: :deanon)
    SettleBetsJob.perform_now
    expect(event.bets.sole.settled_at).to be_nil

    reviewer = create_user("reviewer")
    reviewer.platform_admin!
    ReportReview.new(report, reviewer).apply("confirm")
    expect(SosEvent.exists?(event.id)).to be(false)
    account = first.point_account.reload
    expect(account.balance).to eq(100)
    expect(account.point_entries.refund.sole).to have_attributes(bet_id: nil, amount: 18)
    expect(account.point_entries.stake.sole).to have_attributes(bet_id: nil, amount: -18)
  end
end
