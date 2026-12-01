require "rails_helper"

RSpec.describe "Суд чести", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:password) { "test password with spaces" }
  let(:author) { create_user("author") }
  let(:voter) { create_user("voter") }
  let(:second_voter) { create_user("second") }
  let(:outsider) { create_user("outsider") }
  let(:crew) { Crew.create!(name: "Экипаж", captain: author, settings: { "honor_court" => true }) }
  let(:event) do
    crew.sos_events.create!(initiator: author, occurred_at: Time.current, location_coarse: SosEvent::COARSE_LOCATIONS.first,
      alias_trait: SosEvent::TRAITS.first, alias_location: SosEvent::ALIAS_LOCATIONS.first, alias_codename: SosEvent::CODENAMES.first)
  end

  before do
    [ voter, second_voter ].each { |user| crew.crew_memberships.create!(user: user) }
  end

  def create_user(name)
    User.create!(email: "#{name}@example.invalid", nickname: name, avatar_key: "pelmen", password: password,
      age_confirmed_at: Time.current, rules_accepted_at: Time.current, rules_version: RegistrationGate::RULES_VERSION)
  end

  def log_in(user)
    delete destroy_user_session_path
    post user_session_path, params: { user: { email: user.email, password: password } }
  end

  def vote(verdict, comment: "")
    post vote_crew_sos_event_honor_court_path(crew, event), params: { honor_vote: { verdict: verdict, comment: comment } }
  end

  it "один раз открывает суд, учитывает один голос и скрывает личности голосующих" do
    log_in(voter)
    vote("respectful")
    expect(response).to have_http_status(:not_found)

    expect do
      2.times { post crew_sos_event_honor_court_path(crew, event) }
    end.to change { Notification.where(kind: :honor_court_started).count }.by(3)
    follow_redirect!
    expect(response.body).to include("Проголосовать")

    vote("respectful", comment: "Начался разговор про погоду.")
    expect(response).to redirect_to(crew_sos_event_path(crew, event))
    vote("cringe")
    expect(response).to have_http_status(:unprocessable_content)
    expect(event.honor_votes.sole.verdict).to eq("respectful")

    log_in(author)
    get crew_sos_event_path(crew, event)
    expect(response.body).to include("Уважительно")
    expect(response.body).not_to include(voter.nickname, "Начался разговор про погоду.")
    vote("harassment")
    expect(response).to have_http_status(:not_found)
  end

  it "сразу переносит событие в архив и создаёт связанный материал для платформы" do
    log_in(voter)
    post crew_sos_event_honor_court_path(crew, event)
    vote("consent_violation")
    expect(response).to redirect_to(crew_sos_events_path(crew))
    expect(event.reload.ethics_vetoed_at).to be_present
    expect(event.archived_at).to eq(event.ethics_vetoed_at)
    expect(voter.submitted_reports.sole).to have_attributes(subject: author, reason: "harassment", honor_vote: event.honor_votes.sole)
    expect(author.reload.banned_at).to be_nil
    expect(Penalty.count).to eq(0)

    log_in(second_voter)
    get crew_sos_event_path(crew, event)
    expect(response).to have_http_status(:not_found)
    vote("respectful")
    expect(response).to have_http_status(:not_found)

    log_in(author)
    get crew_sos_events_path(crew, archive: "1")
    expect(response.body).to include(event.alias_label)
    get crew_sos_event_path(crew, event)
    expect(response.body).to include("Этическое вето")
  end

  it "останавливает голосование по сроку, ограничивает доступ и фильтрует комментарий" do
    log_in(outsider)
    post crew_sos_event_honor_court_path(crew, event)
    expect(response).to have_http_status(:not_found)

    log_in(voter)
    crew.update!(settings: { "honor_court" => false })
    post crew_sos_event_honor_court_path(crew, event)
    expect(response).to have_http_status(:not_found)
    crew.update!(settings: { "honor_court" => true })
    post crew_sos_event_honor_court_path(crew, event)
    vote("respectful", comment: "https://example.invalid")
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).not_to include("https://example.invalid")

    travel 25.hours do
      vote("respectful")
      expect(response).to have_http_status(:not_found)
    end
    expect(event.honor_votes).to be_empty
  end
end
