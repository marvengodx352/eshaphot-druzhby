require "rails_helper"

RSpec.describe "Доступ к аккаунту", type: :request do
  let(:password) { "test password with spaces" }
  let!(:owner) { create_user("owner@example.invalid", "Пельмень") }
  let!(:friend) { create_user("friend@example.invalid", "Гусь") }

  def create_user(email, nickname)
    User.create!(email: email, nickname: nickname, avatar_key: "pelmen", password: password,
      age_confirmed_at: Time.current, rules_accepted_at: Time.current, rules_version: RegistrationGate::RULES_VERSION)
  end

  def log_in(user)
    post user_session_path, params: { user: { email: user.email.upcase, password: password } }
  end

  it "отзывает открытую сессию после Discard и сохраняет строку пользователя" do
    log_in(owner)
    expect(response).to redirect_to(profile_path)

    owner.discard!

    get profile_path
    expect(response).to redirect_to(new_user_session_path)
    expect(owner.reload).to be_discarded
  end

  it "отклоняет вход для заблокированного пользователя" do
    owner.update!(banned_at: Time.current)
    log_in(owner)
    expect(response).to redirect_to(new_user_session_path)
    follow_redirect!
    expect(response.body).to include("Неверный email или пароль.")

    get profile_path
    expect(response).to redirect_to(new_user_session_path)
  end

  it "редактирует только свои предпочтения даже при подстановке чужого ID" do
    owner.create_dating_preference!(gender_preference: :non_binary_only)
    log_in(friend)

    patch dating_preference_path, params: {
      dating_preference: { user_id: owner.id, gender_preference: "women", visible_to_crew: "1" }
    }

    expect(response).to redirect_to(profile_path)
    expect(owner.dating_preference.reload).to have_attributes(gender_preference: "non_binary_only")
    expect(friend.reload.dating_preference).to have_attributes(gender_preference: "women", visible_to_crew: false)

    get profile_path, params: { id: owner.id }
    expect(response.body).to include(friend.nickname)
    expect(response.body).not_to include(owner.nickname)

    selected = Nokogiri::HTML(response.body).at_css("select#dating_preference_gender_preference option[selected]")
    expect(selected["value"]).to eq("women")
  end

  it "требует вход для профиля и защищает его от JSON-доступа" do
    get profile_path
    expect(response).to redirect_to(new_user_session_path)

    log_in(owner)
    get profile_path, as: :json
    expect(response).to have_http_status(:not_acceptable)
  end
end
