class WeeklyDraw < ApplicationRecord
  TIME_ZONE = "Europe/Minsk".freeze

  belongs_to :crew
  belongs_to :selected_user, class_name: "User", optional: true
  has_many :entries, class_name: "WeeklyDrawEntry", inverse_of: :weekly_draw

  enum :response, { accepted: "accepted", skipped: "skipped" }, validate: { allow_nil: true }

  validates :week_starts_on, presence: true
  validate :starts_on_monday

  def self.week_of(time = Time.current)
    time.in_time_zone(TIME_ZONE).to_date.beginning_of_week(:monday)
  end

  def self.upcoming_week(time = Time.current)
    week_of(time) + 7
  end

  def self.set_enrollment(crew:, user:, week:, participating:)
    crew.with_lock do
      next_week = upcoming_week
      next false unless week == next_week.iso8601

      draw = crew.weekly_draws.find_by(week_starts_on: next_week)
      if participating
        draw ||= crew.weekly_draws.create!(week_starts_on: next_week)
        draw.entries.find_or_create_by!(user: user)
      else
        draw&.entries&.where(user: user)&.delete_all
      end
      true
    end
  end

  def draw!
    crew.with_lock do
      with_lock do
        now = Time.current
        next if drawn_at || week_starts_on != self.class.week_of(now)

        candidates = entries.joins(:user).merge(User.kept.where(banned_at: nil))
          .where(user_id: crew.crew_memberships.select(:user_id)).pluck(:user_id)
        selected_id = candidates.sample
        update!(drawn_at: now, selected_user_id: selected_id)
        Notification.create!(user_id: selected_id, notifiable: self, kind: :weekly_draw) if selected_id
      end
    end
  end

  def respond(user:, choice:)
    with_lock do
      next false unless selected_user_id == user.id && week_starts_on == self.class.week_of && drawn_at
      next false unless self.class.responses.key?(choice)
      next true if response == choice
      next false if skipped?

      update!(response: choice, responded_at: Time.current)
    end
  end

  private

  def starts_on_monday
    errors.add(:week_starts_on, :invalid) if week_starts_on && !week_starts_on.monday?
  end
end
