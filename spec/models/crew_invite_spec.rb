require "rails_helper"

RSpec.describe CrewInvite, type: :model do
  self.use_transactional_tests = false

  def create_user
    user = User.create!(email: "#{SecureRandom.uuid}@example.invalid", nickname: "Пельмень", avatar_key: "pelmen",
      password: "test password with spaces", age_confirmed_at: Time.current, rules_accepted_at: Time.current,
      rules_version: RegistrationGate::RULES_VERSION)
    @users << user
    user
  end

  def issue_invite
    @crew.crew_invites.build(issued_by: @crew.captain).tap(&:issue)
  end

  def redeem_concurrently(attempts)
    ready = Queue.new
    start = Queue.new
    workers = attempts.map do |invite, user|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          ready << true
          start.pop
          CrewInvite.find(invite.id).redeem!(user).persisted?
        rescue CrewInvite::Unavailable
          false
        end
      end
    end

    workers.size.times { ready.pop }
    workers.size.times { start << true }
    workers.map(&:value)
  end

  before { @users = [] }

  after do
    Crew.where(id: @crew.id).delete_all if @crew
    User.where(id: @users.map(&:id)).delete_all
  end

  it "тратит одну ссылку один раз при одновременном вступлении двух людей" do
    @crew = Crew.create!(name: "Экипаж", captain: create_user)
    invite = issue_invite

    results = redeem_concurrently([ [ invite, create_user ], [ invite, create_user ] ])

    expect(results).to contain_exactly(true, false)
    expect(@crew.crew_memberships.count).to eq(2)
    expect(invite.reload.redeemed_by).to be_present
    expect(invite.redeem!(invite.redeemed_by)).to eq(@crew.crew_memberships.find_by!(user: invite.redeemed_by))
  end

  it "не превышает лимит при одновременном вступлении по разным ссылкам" do
    @crew = Crew.create!(name: "Экипаж", captain: create_user, max_members: 2)
    first = issue_invite
    second = issue_invite

    results = redeem_concurrently([ [ first, create_user ], [ second, create_user ] ])

    expect(results).to contain_exactly(true, false)
    expect(@crew.crew_memberships.count).to eq(2)
    expect(@crew.crew_invites.available.count).to eq(1)
  end
end
