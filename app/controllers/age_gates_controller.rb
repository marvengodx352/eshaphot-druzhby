class AgeGatesController < ApplicationController
  include RegistrationGate

  before_action :require_browser_format

  def show
    redirect_to profile_path if user_signed_in?
  end

  def create
    return redirect_to profile_path, status: :see_other if user_signed_in?

    if params[:age_confirmed] == "1" && params[:rules_accepted] == "1"
      confirm_registration_gate
      redirect_to new_user_registration_path, status: :see_other
    else
      session.delete(:registration_gate)
      flash.now[:alert] = "Подтвердите возраст и примите правила, чтобы зарегистрироваться."
      render :show, status: :unprocessable_content
    end
  end
end
