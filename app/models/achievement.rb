class Achievement < ApplicationRecord
  belongs_to :crew, optional: true
  has_many :user_achievements
  has_many :users, through: :user_achievements

  validates :name, presence: true, length: { maximum: 80 }
  validates :description, presence: true, length: { maximum: 280 }
  validates :icon_key, presence: true, length: { maximum: 64 }
end
