require "rails_helper"

RSpec.describe "Приглашения в экипаж", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:password) { "test password with spaces" }

  def create_user(name)
    User.create!(email: "#{name}@example.invalid", nickname: name, avatar_key: "pelmen", password: password,
      age_confirmed_at: Time.current, rules_accepted_at: Time.current, rules_version: RegistrationGate::RULES_VERSION)
  end

  def log_in(user)
    post user_session_path, params: { user: { email: user.email, password: password } }
  end

  let(:captain) { create_user("captain") }
  let(:guest) { create_user("guest") }
  let(:crew) { Crew.create!(name: "Закрытый экипаж", captain: captain) }
  let(:invite) { crew.crew_invites.build(issued_by: captain) }
  let(:code) { invite.issue }

  it "показывает созданную ссылку один раз, а в базе оставляет хеш" do
    log_in(captain)
    expect do
      post crew_invites_path(crew)
    end.to change(CrewInvite, :count).by(1)
    expect(response).to redirect_to(crew_invites_path(crew))

    follow_redirect!
    document = Nokogiri::HTML(response.body)
    issued_code = document.at_css("#issued_code")["value"]
    expect(document.at_css("#issued_url")["value"]).to end_with("#{join_path}##{issued_code}")
    expect(crew.crew_invites.sole.token_digest).to eq(Digest::SHA256.hexdigest(issued_code))
    expect(response.headers["Cache-Control"]).to include("no-store")

    get crew_invites_path(crew)
    expect(response.body).not_to include(issued_code)
  end

  it "сохраняет приглашение через age gate и регистрацию и ждёт явного вступления" do
    post join_path, params: { invite_code: code }
    expect(response).to redirect_to(join_path)
    follow_redirect!
    expect(response.body).not_to include(crew.name, code)
    expect(crew.crew_memberships.count).to eq(1)

    post age_gate_path, params: { age_confirmed: "1", rules_accepted: "1" }
    post user_registration_path, params: { user: { email: "new@example.invalid", nickname: "Новый", avatar_key: "pelmen",
      password: password, password_confirmation: password } }
    expect(response).to redirect_to(join_path)
    follow_redirect!
    expect(response.body).to include(crew.name)
    expect(crew.crew_memberships.count).to eq(1)

    expect do
      post accept_join_path
    end.to change { crew.crew_memberships.count }.by(1)

    expect(response).to redirect_to(crew_path(crew))
    expect(invite.reload.redeemed_by.email).to eq("new@example.invalid")

    post join_path, params: { invite_code: code }
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "возвращает после входа к приглашению, но проверяет отзыв при вступлении" do
    post join_path, params: { invite_code: code }
    log_in(guest)
    expect(response).to redirect_to(join_path)

    invite.revoke!
    expect do
      post accept_join_path
    end.not_to change { crew.crew_memberships.count }

    follow_redirect!
    expect(response.body).to include("Приглашение недействительно")
    expect(response.body).not_to include(crew.name)
  end

  it "позволяет заменить ожидающее приглашение другим кодом" do
    second_crew = Crew.create!(name: "Другой экипаж", captain: captain)
    second_invite = second_crew.crew_invites.build(issued_by: captain)
    second_code = second_invite.issue
    log_in(guest)
    post join_path, params: { invite_code: code }
    follow_redirect!
    expect(response.body).to include(crew.name, "Ввести другой код")

    post join_path, params: { invite_code: second_code }
    post accept_join_path
    expect(response).to redirect_to(crew_path(second_crew))
    expect(second_invite.reload.redeemed_by).to eq(guest)
    expect(invite.reload).to be_available
  end

  it "отклоняет просроченный код и не расходует приглашение при заполненном экипаже" do
    crew.update!(max_members: 1)
    log_in(guest)
    post join_path, params: { invite_code: code }
    post accept_join_path
    follow_redirect!
    expect(response.body).to include("пока нет свободных мест")
    expect(invite.reload).to be_available

    travel 49.hours do
      post join_path, params: { invite_code: code }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).not_to include(crew.name)
    end
  end
end
