module Users
  class SessionsController < Devise::SessionsController
    before_action :require_browser_format

    rate_limit to: 20, within: 3.minutes, only: :create
  end
end
