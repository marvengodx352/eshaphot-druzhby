require "rails_helper"

RSpec.describe "Управление экипажем", type: :request do
  let(:password) { "test password with spaces" }

  def create_user(name)
    User.create!(email: "#{name}@example.invalid", nickname: name, avatar_key: "pelmen", password: password,
      age_confirmed_at: Time.current, rules_accepted_at: Time.current, rules_version: RegistrationGate::RULES_VERSION)
  end

  def log_in(user)
    post user_session_path, params: { user: { email: user.email, password: password } }
  end

  let(:captain) { create_user("captain") }
  let(:other) { create_user("other") }
  let(:crew) { Crew.create!(name: "Открытый космос", captain: captain, settings: { "future_setting" => "preserved" }) }

  it "создаёт экипаж с капитаном из сессии и сохраняет только допустимые настройки" do
    log_in(captain)
    get new_crew_path
    expect(response).to have_http_status(:ok)

    expect do
      post crews_path, params: { crew: { name: "Шкаф", motto: "На орбиту", max_members: "12", captain_id: other.id,
        modules: { betting: "1", honor_court: "0", new_module: "1" }, penalty_rule_keys: %w[hot_dog_costume forged] } }
    end.to change(Crew, :count).by(1)

    created = captain.captained_crews.sole
    expect(response).to redirect_to(crew_path(created))
    expect(created.crew_memberships.sole).to be_captain
    expect(created.settings).to eq("betting" => true, "honor_court" => false, "penalty_rule_keys" => [ "hot_dog_costume" ])

    follow_redirect!
    expect(response.body).to include("Тотализатор", "Включён")
    expect(response.body).not_to include(captain.email)
  end

  it "изолирует список и страницу чужого экипажа" do
    crew
    log_in(other)

    get crews_path
    expect(response.body).not_to include(crew.name)
    get crew_path(crew)
    expect(response).to have_http_status(:not_found)
  end

  it "разрешает изменение настроек и назначения только капитану" do
    member = crew.crew_memberships.create!(user: other, role: :moderator)
    log_in(other)

    patch crew_path(crew), params: { crew: { name: "Подмена" } }
    expect(response).to have_http_status(:not_found)
    post crew_invites_path(crew)
    expect(response).to have_http_status(:not_found)
    patch crew_membership_path(crew, member), params: { crew_membership: { role: "member" } }
    expect(response).to have_http_status(:not_found)
    delete destroy_user_session_path

    log_in(captain)
    get edit_crew_path(crew)
    expect(response).to have_http_status(:ok)
    patch crew_path(crew), params: { crew: { modules: { betting: "1" }, penalty_rule_keys: [ "" ] } }
    expect(response).to redirect_to(crew_path(crew))
    expect(crew.reload.settings).to include("betting" => true, "future_setting" => "preserved", "penalty_rule_keys" => [])

    patch crew_membership_path(crew, member), params: { crew_membership: { role: "captain" } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(member.reload).to be_moderator

    patch crew_membership_path(crew, member), params: { crew_membership: { role: "member" } }
    expect(response).to redirect_to(crew_path(crew))
    expect(member.reload).to be_member
  end

  it "не уменьшает вместимость ниже числа записанных участников" do
    crew.crew_memberships.create!(user: other)
    log_in(captain)

    patch crew_path(crew), params: { crew: { max_members: "1" } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("не может быть меньше текущего числа участников")
    expect(crew.reload.max_members).to eq(12)
  end
end
