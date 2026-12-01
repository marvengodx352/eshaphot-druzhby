class AccountSanction < ApplicationRecord
  belongs_to :user
  belongs_to :report, optional: true
  belongs_to :issued_by, class_name: "User", optional: true
  belongs_to :reviewed_by, class_name: "User", optional: true

  enum :kind, { warning: "warning", ban: "ban" }, validate: true

  validates :reason, inclusion: { in: ->(_) { Report.reasons.keys } }

  scope :active_bans, -> { ban.where(revoked_at: nil) }
  scope :pending_appeal, -> { where.not(appealed_at: nil).where(appeal_resolved_at: nil) }

  def appealable?
    revoked_at.nil? && appealed_at.nil?
  end

  def appeal_pending?
    appealed_at.present? && appeal_resolved_at.nil?
  end

  def request_appeal(user_id:)
    with_lock do
      next false unless self.user_id == user_id && appealable?

      update!(appealed_at: Time.current)
      record_audit!(user, "appeal")
      true
    end
  end

  def review(actor:, decision:)
    user.with_lock do
      with_lock do
        next false if revoked_at || !decision.in?(%w[lift uphold])
        next false if decision == "uphold" && !appeal_pending?

        now = Time.current
        lifted = decision == "lift"
        attributes = { reviewed_by: actor }
        attributes.merge!(appeal_resolved_at: now, appeal_overturned: lifted) if appeal_pending?
        attributes[:revoked_at] = now if lifted
        update!(attributes)

        user.update!(banned_at: nil) if lifted && ban? && user.banned_at == created_at
        record_audit!(actor, decision)
        true
      end
    end
  end

  def record_audit!(actor, action)
    AuditLog.create!(actor: actor, auditable: self, action: "sanction.#{action}", change_data: { kind: kind, reason: reason })
  end
end
