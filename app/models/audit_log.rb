class AuditLog < ApplicationRecord
  belongs_to :actor, class_name: "User", optional: true
  belongs_to :auditable, polymorphic: true, optional: true

  validates :auditable_id, :auditable_type, presence: true
  validates :action, presence: true, length: { maximum: 64 }
  validate :change_data_is_an_object

  private

  def change_data_is_an_object
    errors.add(:change_data, :invalid) unless change_data.is_a?(Hash)
  end
end
