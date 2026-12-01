require "rails_helper"

RSpec.describe "Политики экипажа" do
  def create_user(nickname, role: :user)
    User.create!(email: "#{nickname}@example.invalid", nickname: nickname, avatar_key: "pelmen",
      password: "test password with spaces", age_confirmed_at: Time.current, rules_accepted_at: Time.current,
      rules_version: RegistrationGate::RULES_VERSION, role: role)
  end

  let(:captain) { create_user("captain") }
  let(:moderator) { create_user("moderator") }
  let(:member) { create_user("member") }
  let(:stranger) { create_user("stranger") }
  let(:admin) { create_user("admin", role: :platform_admin) }
  let!(:crew) { Crew.create!(name: "Экипаж", captain: captain, max_members: 3) }
  let!(:event) do
    crew.sos_events.create!(initiator: member, location_coarse: SosEvent::COARSE_LOCATIONS.first,
      alias_trait: SosEvent::TRAITS.first, alias_location: SosEvent::ALIAS_LOCATIONS.first,
      alias_codename: SosEvent::CODENAMES.first, occurred_at: Time.current)
  end

  before do
    crew.crew_memberships.create!(user: moderator, role: :moderator)
    crew.crew_memberships.create!(user: member)
  end

  it "назначает капитана при создании и считает его в лимите экипажа" do
    expect(crew.crew_memberships.find_by!(user: captain)).to be_captain
    expect(crew.crew_memberships.create(user: stranger).errors[:crew]).to be_present
    expect(crew.crew_memberships.count).to eq(3)
  end

  it "даёт капитану приглашения, а капитану и модератору — доступ к модерации" do
    expect(CrewPolicy.new(captain, crew).invite?).to be(true)
    expect(CrewPolicy.new(moderator, crew).invite?).to be(false)
    expect(CrewPolicy.new(captain, crew).moderate?).to be(true)
    expect(CrewPolicy.new(moderator, crew).moderate?).to be(true)
    expect(CrewPolicy.new(member, crew).moderate?).to be(false)
    expect(CrewPolicy.new(stranger, crew).show?).to be(false)
    expect(CrewPolicy::Scope.new(admin, Crew).resolve).to be_empty
    expect(SosEventPolicy.new(admin, event).moderate?).to be(true)
    expect(SosEventPolicy.new(admin, event).show?).to be(false)
  end

  it "показывает личный архив только автору, а скрытое событие только в контексте модерации" do
    event.update!(archived_at: Time.current)
    expect(SosEventPolicy.new(member, event).show?).to be(true)
    expect(SosEventPolicy.new(moderator, event).show?).to be(false)
    expect(SosEventPolicy::Scope.new(captain, SosEvent).resolve).to be_empty
    expect(SosEventPolicy::Scope.new(member, SosEvent).resolve).to contain_exactly(event)

    event.update!(archived_at: nil, hidden_at: Time.current)
    expect(SosEventPolicy.new(member, event).show?).to be(false)
    expect(SosEventPolicy.new(moderator, event).moderate?).to be(true)
    expect(SosEventPolicy::Scope.new(member, SosEvent).resolve).to be_empty
  end

  it "ограничивает просмотр и выборку предпочтений владельцем для всех ролей" do
    preference = member.create_dating_preference!(gender_preference: :men, visible_to_crew: true)

    expect(DatingPreferencePolicy.new(member, preference).show?).to be(true)
    [ captain, moderator, admin, stranger, nil ].each do |viewer|
      expect(DatingPreferencePolicy.new(viewer, preference).show?).to be_falsey
      expect(DatingPreferencePolicy::Scope.new(viewer, DatingPreference).resolve).to be_empty
    end
  end
end
