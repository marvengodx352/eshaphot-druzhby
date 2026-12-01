class ModerationAction < ApplicationRecord
  belongs_to :moderator, class_name: "User"
  belongs_to :target, polymorphic: true, optional: true

  enum :action_type, {
    hide_event: "hide_event", hide_message: "hide_message", ban_user: "ban_user", warn_user: "warn_user",
    delete_data: "delete_data"
  }, validate: true

  validates :target_id, :target_type, presence: true
  validates :notes, length: { maximum: 280 }
end
