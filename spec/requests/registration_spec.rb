require "rails_helper"

RSpec.describe "Регистрация", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:password) { "test password with spaces" }
  let(:credentials) do
    {
      email: "new@example.invalid", nickname: "Пельмень", avatar_key: "pelmen",
      password: password, password_confirmation: password
    }
  end
  let(:turbo_headers) { { "Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" } }

  it "показывает правила и требует обе отметки" do
    get root_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Правила экипажей")

    post age_gate_path, params: { age_confirmed: "1" }, headers: turbo_headers
    expect(response).to have_http_status(:unprocessable_content)

    get new_user_registration_path
    expect(response).to redirect_to(age_gate_path)
  end

  it "отклоняет прямой POST с поддельными отметками" do
    expect do
      post user_registration_path, params: { user: credentials.merge(age_confirmed_at: Time.current, rules_accepted_at: Time.current) }
    end.not_to change(User, :count)

    expect(response).to redirect_to(age_gate_path)
  end

  it "создаёт обычного участника и берёт отметки только из серверной сессии" do
    post age_gate_path, params: { age_confirmed: "1", rules_accepted: "1" }, headers: turbo_headers
    expect(response).to have_http_status(:see_other)
    expect(response).to redirect_to(new_user_registration_path)

    follow_redirect!
    expect(response).to have_http_status(:ok)

    expect do
      post user_registration_path, headers: turbo_headers, params: {
        user: credentials.merge(role: "platform_admin", age_confirmed_at: "2000-01-01", rules_version: "forged")
      }
    end.to change(User, :count).by(1)

    expect(response).to have_http_status(:see_other)
    expect(response).to redirect_to(profile_path)

    user = User.find_by!(email: credentials[:email])
    expect(user).to be_user
    expect(user.age_confirmed_at).to be_within(3.seconds).of(Time.current)
    expect(user.rules_accepted_at).to eq(user.age_confirmed_at)
    expect(user.rules_version).to eq(RegistrationGate::RULES_VERSION)
    expect(user.encrypted_password).not_to eq(password)

    follow_redirect!
    expect(response).to have_http_status(:ok)
    expect(response.headers["Cache-Control"]).to include("no-store")
    expect(response.headers["X-Robots-Tag"]).to eq("noindex, nofollow")
  end

  it "просит подтвердить возраст заново после истечения срока" do
    post age_gate_path, params: { age_confirmed: "1", rules_accepted: "1" }

    travel 31.minutes do
      expect do
        post user_registration_path, params: { user: credentials }
      end.not_to change(User, :count)
      expect(response).to redirect_to(age_gate_path)
    end
  end

  it "отклоняет слишком длинный в байтах пароль и сохраняет возможность повторить отправку" do
    post age_gate_path, params: { age_confirmed: "1", rules_accepted: "1" }

    expect do
      post user_registration_path, headers: turbo_headers, params: {
        user: credentials.merge(password: "ш" * 37, password_confirmation: "ш" * 37)
      }
    end.not_to change(User, :count)

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("72 байт")

    post user_registration_path, params: { user: credentials }
    expect(response).to redirect_to(profile_path)
  end

  it "не принимает JSON-регистрацию" do
    post age_gate_path, params: { age_confirmed: "1", rules_accepted: "1" }

    expect do
      post user_registration_path, params: { user: credentials }, as: :json
    end.not_to change(User, :count)

    expect(response).to have_http_status(:not_acceptable)
  end
end
