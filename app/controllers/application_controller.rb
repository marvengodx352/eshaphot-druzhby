class ApplicationController < ActionController::Base
  include Pundit::Authorization

  before_action :set_privacy_headers

  rescue_from Pundit::NotAuthorizedError, with: -> { head :not_found }

  protected

  def after_sign_in_path_for(_user)
    session[:pending_crew_invite_id] ? join_path : profile_path
  end

  def require_browser_format
    head :not_acceptable unless request.format.html? || request.format.turbo_stream?
  end

  private

  def set_privacy_headers
    no_store
    response.headers["X-Robots-Tag"] = "noindex, nofollow"
  end
end
