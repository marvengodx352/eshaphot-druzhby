class AccountReviewsController < ApplicationController
  PROOF_LIFETIME = 15.minutes

  before_action :require_browser_format

  rate_limit to: 8, within: 10.minutes, only: :create, name: "ip"
  rate_limit to: 12, within: 10.minutes, only: :create, name: "email", by: -> { Digest::SHA256.hexdigest(review_email) }

  def show
    @sanction = reviewed_sanction
  end

  def create
    credentials = params.expect(account_review: %i[email password])
    sanction = authenticate_review(review_email, credentials[:password])
    if sanction
      reset_session
      session[:account_review_proof] = {
        "sanction_id" => sanction.id, "user_id" => sanction.user_id, "session_version" => sanction.user.session_version,
        "expires_at" => PROOF_LIFETIME.from_now.to_i
      }
      redirect_to account_review_path, status: :see_other
    else
      session.delete(:account_review_proof)
      flash.now[:alert] = "Проверьте данные или войдите в приложение, чтобы увидеть решения по аккаунту."
      render :show, status: :unprocessable_content
    end
  end

  def appeal
    sanction = reviewed_sanction
    unless sanction
      return redirect_to account_review_path, status: :see_other, alert: "Подтвердите доступ к рассмотрению заново."
    end

    if sanction.request_appeal(user_id: session[:account_review_proof]["user_id"])
      redirect_to account_review_path, status: :see_other, notice: "Апелляция отправлена."
    else
      redirect_to account_review_path, status: :see_other, alert: "Статус санкции уже изменился."
    end
  end

  def destroy
    session.delete(:account_review_proof)
    redirect_to account_review_path, status: :see_other
  end

  private

  def review_email
    fields = params[:account_review]
    email = fields[:email] if fields.is_a?(ActionController::Parameters)
    email.is_a?(String) ? email.strip.downcase : ""
  end

  def authenticate_review(email, password)
    return unless email.present? && email.bytesize <= 254 && password.is_a?(String) && password.bytesize.in?(1..User::MAX_PASSWORD_BYTES)

    user = User.find_for_database_authentication(email: email)
    if user&.encrypted_password.present?
      return unless user.valid_password?(password) && user.kept? && user.banned_at

      user.account_sanctions.active_bans.first
    else
      Devise::Encryptor.digest(User, password)
      nil
    end
  end

  def reviewed_sanction
    proof = session[:account_review_proof]
    return unless proof && proof["expires_at"].to_i > Time.current.to_i

    sanction = AccountSanction.ban.includes(:user).find_by(id: proof["sanction_id"], user_id: proof["user_id"])
    sanction if sanction&.user&.kept? && sanction.user.session_version == proof["session_version"]
  end
end
