class ProfilesController < ApplicationController
  before_action :require_browser_format
  before_action :authenticate_user!
  after_action :verify_authorized

  def show
    @profile = authorize current_user
    @dating_preference = @profile.dating_preference || @profile.build_dating_preference
    authorize @dating_preference
  end
end
