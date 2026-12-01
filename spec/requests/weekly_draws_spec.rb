require "rails_helper"

RSpec.describe "Еженедельный жребий", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:password) { "test password with spaces" }
  let(:captain) { create_user("captain") }
  let(:volunteer) { create_user("volunteer") }
  let(:withdrawn) { create_user("withdrawn") }
  let(:banned) { create_user("banned") }
  let(:outsider) { create_user("outsider") }
  let(:crew) { Crew.create!(name: "Экипаж", captain: captain) }
  let(:zone) { Time.find_zone!(WeeklyDraw::TIME_ZONE) }

  after { travel_back }

  def create_user(name)
    User.create!(email: "#{name}@example.invalid", nickname: name, avatar_key: "pelmen", password: password,
      age_confirmed_at: Time.current, rules_accepted_at: Time.current, rules_version: RegistrationGate::RULES_VERSION)
  end

  def log_in(user)
    post user_session_path, params: { user: { email: user.email, password: password } }
  end

  it "выбирает только записавшегося активного участника и позволяет пропустить без последствий" do
    travel_to zone.local(2026, 12, 6, 23, 40)
    [ volunteer, withdrawn, banned ].each { |user| crew.crew_memberships.create!(user: user) }
    volunteer.create_dating_preference!(gender_preference: :non_binary_only)
    next_week = WeeklyDraw.upcoming_week.iso8601

    log_in(volunteer)
    get crew_weekly_draw_path(crew)
    expect(response.body).to include("Записаться на жребий")
    2.times { post enroll_crew_weekly_draw_path(crew), params: { enrollment: { week: next_week, participating: "1" } } }
    draw = crew.weekly_draws.sole
    expect(draw.entries.pluck(:user_id)).to eq([ volunteer.id ])
    [ withdrawn, banned, outsider ].each { |user| draw.entries.create!(user: user) }
    banned.update!(banned_at: Time.current)
    WeeklyDraw.set_enrollment(crew: crew, user: withdrawn, week: next_week, participating: false)

    WeeklyDrawJob.perform_now
    expect(draw.reload.drawn_at).to be_nil
    travel_to zone.local(2026, 12, 7, 0, 6)

    expect do
      2.times { WeeklyDrawJob.perform_now }
    end.to change { Notification.where(kind: :weekly_draw).count }.by(1)
    expect(draw.reload.selected_user).to eq(volunteer)
    expect(volunteer.notifications.sole.notifiable).to eq(draw)

    get crew_weekly_draw_path(crew)
    expect(response.body).to include("жребий выбрал вас")
    patch respond_crew_weekly_draw_path(crew), params: { draw_id: draw.id, choice: "accepted" }
    expect(draw.reload).to be_accepted

    expect do
      patch respond_crew_weekly_draw_path(crew), params: { draw_id: draw.id, choice: "skipped" }
    end.not_to change(Penalty, :count)
    expect(draw.reload).to be_skipped
    patch respond_crew_weekly_draw_path(crew), params: { draw_id: draw.id, choice: "accepted" }
    expect(draw.reload).to be_skipped

    delete destroy_user_session_path
    log_in(captain)
    get crew_weekly_draw_path(crew)
    expect(response.body).not_to include(volunteer.nickname)
    patch respond_crew_weekly_draw_path(crew), params: { draw_id: draw.id, choice: "accepted" }
    expect(response).to have_http_status(:not_found)
  end

  it "отклоняет устаревшую форму и не даёт постороннему записаться" do
    travel_to zone.local(2026, 12, 6, 23, 59)
    next_week = WeeklyDraw.upcoming_week.iso8601
    crew
    log_in(captain)
    travel_to zone.local(2026, 12, 7, 0, 1)

    expect do
      post enroll_crew_weekly_draw_path(crew), params: { enrollment: { week: next_week, participating: "1" } }
    end.not_to change(WeeklyDrawEntry, :count)

    delete destroy_user_session_path
    log_in(outsider)
    post enroll_crew_weekly_draw_path(crew), params: { enrollment: { week: WeeklyDraw.upcoming_week.iso8601, participating: "1" } }
    expect(response).to have_http_status(:not_found)
  end
end
