require "rails_helper"

RSpec.describe "События SOS", type: :request do
  let(:password) { "test password with spaces" }
  let(:author) { create_user("author") }
  let(:member) { create_user("member") }
  let(:outsider) { create_user("outsider") }
  let(:crew) { Crew.create!(name: "Экипаж", captain: author) }
  let(:fields) do
    { alias_trait: SosEvent::TRAITS.first, alias_location: SosEvent::ALIAS_LOCATIONS.first,
      alias_codename: SosEvent::CODENAMES.first, location_coarse: SosEvent::COARSE_LOCATIONS.first,
      status: "planned", memo: "Начался разговор про погоду." }
  end

  def create_user(name)
    User.create!(email: "#{name}@example.invalid", nickname: name, avatar_key: "pelmen", password: password,
      age_confirmed_at: Time.current, rules_accepted_at: Time.current, rules_version: RegistrationGate::RULES_VERSION)
  end

  def log_in(user)
    post user_session_path, params: { user: { email: user.email, password: password } }
  end

  it "публикует псевдоним и разрешённый текст в ленте экипажа" do
    log_in(author)
    get new_crew_sos_event_path(crew)
    expect(response.body).to include("Конструктор псевдонима")

    expect do
      post crew_sos_events_path(crew), params: { sos_event: fields }
    end.to change(SosEvent, :count).by(1)

    event = crew.sos_events.sole
    expect(response).to redirect_to(crew_sos_event_path(crew, event))
    expect(event.sos_event_participants.sole).to have_attributes(user: author, role: "initiator")
    follow_redirect!
    expect(response.body).to include(event.alias_label, fields[:memo])
    get crew_sos_events_path(crew)
    expect(response.body).to include(event.alias_label)
  end

  it "блокирует точные локации, имена, контакты, ссылки, номера и медиа" do
    log_in(author)
    blocked_changes = [ { alias_codename: "Александр" }, { location_coarse: "Садовая 123" }, { memo: "Подошёл Александр" },
      { memo: "Телефон +7 000 000 00 00" }, { memo: "example.invalid" }, { memo: "@test_account" }, { memo: "А000АА" },
      { media: "encoded" }, { memo: { nested: "encoded" } } ]

    expect do
      blocked_changes.each do |changes|
        post crew_sos_events_path(crew), params: { sos_event: fields.merge(changes) }
        expect(response).to have_http_status(:unprocessable_content)
      end
      upload = Rack::Test::UploadedFile.new(StringIO.new("test"), "image/png", original_filename: "test.png")
      post crew_sos_events_path(crew), params: { sos_event: fields.merge(media: upload) }
      expect(response).to have_http_status(:unprocessable_content)
    end.not_to change(SosEvent, :count)
  end

  it "разрешает автору редактирование и личный архив, сохраняя изоляцию экипажа" do
    event = crew.sos_events.create!(fields.merge(initiator: author, occurred_at: Time.current))
    crew.crew_memberships.create!(user: member)
    log_in(outsider)
    get crew_sos_event_path(crew, event)
    expect(response).to have_http_status(:not_found)
    delete destroy_user_session_path

    log_in(member)
    patch crew_sos_event_path(crew, event), params: { sos_event: { status: "success" } }
    expect(response).to have_http_status(:not_found)
    delete destroy_user_session_path

    log_in(author)
    patch crew_sos_event_path(crew, event), params: { sos_event: { status: "bailed" } }
    expect(event.reload).to be_bailed
    patch archive_crew_sos_event_path(crew, event)
    expect(response).to redirect_to(crew_sos_events_path(crew, archive: "1"))
    follow_redirect!
    expect(response.body).to include(event.alias_label)
    get crew_sos_events_path(crew)
    expect(response.body).not_to include(event.alias_label)
    delete destroy_user_session_path

    log_in(member)
    get crew_sos_event_path(crew, event)
    expect(response).to have_http_status(:not_found)
  end

  it "исключает из архива события за пределами срока хранения" do
    event = crew.sos_events.create!(fields.merge(initiator: author, occurred_at: 91.days.ago, created_at: 91.days.ago,
      archived_at: 90.days.ago))
    log_in(author)
    get crew_sos_events_path(crew, archive: "1")
    expect(response.body).not_to include(event.alias_label)
    get crew_sos_event_path(crew, event)
    expect(response).to have_http_status(:not_found)

    current = crew.sos_events.create!(fields.merge(initiator: author, occurred_at: Time.current))
    PruneSosEventsJob.perform_now
    expect(SosEvent.exists?(event.id)).to be(false)
    expect(SosEventParticipant.exists?(sos_event_id: event.id)).to be(false)
    expect(SosEvent.exists?(current.id)).to be(true)
  end
end
