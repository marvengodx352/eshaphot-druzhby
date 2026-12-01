Devise.setup do |config|
  require "devise/orm/active_record"

  config.password_length = 12..72
  config.stretches = Rails.env.test? ? 1 : 12
  config.sign_out_via = :delete
  config.paranoid = true
  config.responder.error_status = :unprocessable_content
  config.responder.redirect_status = :see_other
end
