require "rails_helper"

RSpec.describe BetPlacement, type: :model do
  self.use_transactional_tests = false

  def create_user
    user = User.create!(email: "#{SecureRandom.uuid}@example.invalid", nickname: "Гусь", avatar_key: "goose",
      password: "test password with spaces", age_confirmed_at: Time.current, rules_accepted_at: Time.current,
      rules_version: RegistrationGate::RULES_VERSION)
    @users << user
    user
  end

  def create_event
    @crew.sos_events.create!(initiator: @crew.captain, occurred_at: Time.current,
      location_coarse: SosEvent::COARSE_LOCATIONS.first, alias_trait: SosEvent::TRAITS.first,
      alias_location: SosEvent::ALIAS_LOCATIONS.first, alias_codename: SosEvent::CODENAMES.first)
  end

  before { @users = [] }

  after do
    Crew.where(id: @crew.id).delete_all if @crew
    User.where(id: @users.map(&:id)).delete_all
  end

  it "не позволяет двум параллельным ставкам на разные SOS потратить одни баллы" do
    @crew = Crew.create!(name: "Экипаж", captain: create_user, settings: { "betting" => true })
    user = create_user
    @crew.crew_memberships.create!(user: user)
    events = [ create_event, create_event ]
    ready = Queue.new
    start = Queue.new

    workers = events.map do |event|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          ready << true
          start.pop
          bet = SosEvent.find(event.id).bets.build(user_id: user.id, amount: 70, outcome: :will_bail)
          BetPlacement.new(bet).call
        end
      end
    end
    workers.size.times { ready.pop }
    workers.size.times { start << true }

    expect(workers.map(&:value)).to contain_exactly(true, false)
    expect(user.point_account.reload.balance).to eq(30)
    expect(user.point_account.point_entries.stake.sole.amount).to eq(-70)
    expect(user.bets.count).to eq(1)
  end
end
