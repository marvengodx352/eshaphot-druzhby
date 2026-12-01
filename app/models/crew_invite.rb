class CrewInvite < ApplicationRecord
  LIFETIME = 48.hours
  CODE_FORMAT = /\A[A-Za-z0-9_-]{43}\z/
  Unavailable = Class.new(StandardError)

  belongs_to :crew
  belongs_to :issued_by, class_name: "User", optional: true
  belongs_to :redeemed_by, class_name: "User", optional: true

  validates :token_digest, presence: true, length: { is: 64 }
  validates :expires_at, presence: true
  validates :issued_by, presence: true, on: :create

  scope :available, -> { where(redeemed_at: nil, revoked_at: nil).where("expires_at > ?", Time.current) }

  def self.find_available_by_code(code)
    return unless CODE_FORMAT.match?(code)

    available.find_by(token_digest: Digest::SHA256.hexdigest(code))
  end

  def issue
    code = SecureRandom.urlsafe_base64(32)
    self.token_digest = Digest::SHA256.hexdigest(code)
    self.expires_at = LIFETIME.from_now
    save!
    code
  end

  def available?
    redeemed_at.nil? && revoked_at.nil? && expires_at.future?
  end

  def redeem!(user)
    crew.with_lock do
      with_lock do
        membership = crew.crew_memberships.find_by(user: user)
        return membership if membership && redeemed_by_id == user.id
        raise Unavailable unless available?
        return membership if membership

        membership = crew.crew_memberships.build(user: user)
        update!(redeemed_by: user, redeemed_at: Time.current) if membership.save
        membership
      end
    end
  end

  def revoke!
    with_lock do
      update!(revoked_at: Time.current) if available?
    end
  end
end
