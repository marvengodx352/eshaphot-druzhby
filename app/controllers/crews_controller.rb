class CrewsController < ApplicationController
  before_action :require_browser_format
  before_action :authenticate_user!
  before_action :find_crew, only: %i[show edit update]
  after_action :verify_policy_scoped, only: :index
  after_action :verify_authorized, except: :index

  def index
    @crews = policy_scope(Crew).order(:name)
  end

  def show
    authorize @crew
    @memberships = @crew.crew_memberships.joins(:user).merge(User.kept.where(banned_at: nil)).includes(:user).order(:joined_at)
    @member_count = @crew.crew_memberships.count
    @can_manage = policy(@crew).update?
  end

  def new
    @crew = authorize Crew.new(captain: current_user), :create?
  end

  def create
    @crew = authorize Crew.new(captain: current_user)
    assign_form_attributes

    if @crew.save
      redirect_to @crew, status: :see_other, notice: "Экипаж создан."
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
    authorize @crew, :update?
  end

  def update
    saved = @crew.with_lock do
      authorize @crew
      assign_form_attributes
      @crew.save
    end

    if saved
      redirect_to @crew, status: :see_other, notice: "Настройки экипажа сохранены."
    else
      render :edit, status: :unprocessable_content
    end
  end

  private

  def find_crew
    @crew = policy_scope(Crew).find(params[:id])
  end

  def assign_form_attributes
    fields = params.expect(crew: [ :name, :motto, :max_members, modules: Crew::MODULES, penalty_rule_keys: [] ])
    @crew.assign_attributes(fields.slice(:name, :motto, :max_members))

    settings = @crew.settings.dup
    if fields[:modules]
      settings.merge!(fields[:modules].to_h.transform_values { |value| value == "1" })
    end
    if fields.key?(:penalty_rule_keys)
      settings["penalty_rule_keys"] = Crew::PENALTY_RULES & fields[:penalty_rule_keys]
    end
    @crew.settings = settings
  end
end
