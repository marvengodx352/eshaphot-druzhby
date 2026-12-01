class DatingPreference < ApplicationRecord
  belongs_to :user, inverse_of: :dating_preference

  enum :gender_preference, {
    any: "any", women: "women", men: "men", non_binary_only: "non_binary_only",
    prefer_not_to_say: "prefer_not_to_say"
  }, validate: true, prefix: true

  validates :user_id, uniqueness: true
end
