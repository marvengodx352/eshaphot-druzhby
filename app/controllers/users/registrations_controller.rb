module Users
  class RegistrationsController < Devise::RegistrationsController
    include RegistrationGate

    before_action :require_browser_format
    before_action :require_registration_gate
    before_action :configure_sign_up_params, only: :create

    rate_limit to: 12, within: 10.minutes, only: :create

    def create
      super { |user| session.delete(:registration_gate) if user.persisted? }
    rescue ActiveRecord::RecordNotUnique
      resource.errors.add(:email, :taken)
      clean_up_passwords(resource)
      set_minimum_password_length
      render :new, status: :unprocessable_content
    end

    protected

    def sign_up_params
      super.merge(@registration_gate_attributes)
    end

    private

    def require_registration_gate
      @registration_gate_attributes = registration_gate_attributes
      return if @registration_gate_attributes

      redirect_to age_gate_path, status: :see_other, alert: "Перед регистрацией подтвердите возраст и примите правила."
    end

    def configure_sign_up_params
      devise_parameter_sanitizer.permit(:sign_up, keys: %i[nickname avatar_key])
    end
  end
end
