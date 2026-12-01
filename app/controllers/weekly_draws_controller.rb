class WeeklyDrawsController < ApplicationController
  before_action :require_browser_format
  before_action :authenticate_user!
  before_action :find_crew
  after_action :verify_authorized

  def show
    now = Time.current
    @week = WeeklyDraw.week_of(now)
    @upcoming_week = WeeklyDraw.upcoming_week(now)
    @draw = @crew.weekly_draws.find_by(week_starts_on: @week)
    upcoming = @crew.weekly_draws.find_by(week_starts_on: @upcoming_week)
    @enrolled = upcoming&.entries&.exists?(user: current_user)
  end

  def enroll
    enrollment = params.expect(enrollment: %i[week participating])
    return head :unprocessable_content unless enrollment[:participating].in?(%w[0 1])

    success = WeeklyDraw.set_enrollment(crew: @crew, user: current_user, week: enrollment[:week],
      participating: enrollment[:participating] == "1")
    if success
      redirect_to crew_weekly_draw_path(@crew), status: :see_other, notice: "Участие обновлено."
    else
      redirect_to crew_weekly_draw_path(@crew), status: :see_other, alert: "Неделя сменилась. Проверьте дату нового жребия."
    end
  end

  def respond
    @draw = authorize @crew.weekly_draws.find(params.expect(:draw_id))
    success = @draw.respond(user: current_user, choice: params.expect(:choice))
    if success
      redirect_to crew_weekly_draw_path(@crew), status: :see_other, notice: "Ответ сохранён."
    else
      redirect_to crew_weekly_draw_path(@crew), status: :see_other, alert: "Этот ответ уже нельзя изменить."
    end
  end

  private

  def find_crew
    @crew = authorize policy_scope(Crew).find(params[:crew_id]), :show?
  end
end
