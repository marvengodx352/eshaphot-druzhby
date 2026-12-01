class DatingPreferencesController < ApplicationController
  before_action :require_browser_format
  before_action :authenticate_user!
  after_action :verify_authorized

  def update
    @profile = current_user
    saved = @profile.with_lock do
      @dating_preference = @profile.dating_preference || @profile.build_dating_preference
      authorize @dating_preference
      @dating_preference.update(preference_params)
    end

    if saved
      redirect_to profile_path, status: :see_other, notice: "Настройки знакомств сохранены."
    else
      render "profiles/show", status: :unprocessable_content
    end
  end

  private

  def preference_params
    params.expect(dating_preference: [ :gender_preference ])
  end
end
