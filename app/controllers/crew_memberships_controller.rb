class CrewMembershipsController < ApplicationController
  before_action :require_browser_format
  before_action :authenticate_user!
  after_action :verify_authorized

  def update
    crew = policy_scope(Crew).find(params[:crew_id])
    membership = crew.crew_memberships.find(params[:id])
    authorize membership, :change_role?

    role = params.expect(crew_membership: [ :role ])[:role]
    return head :unprocessable_content unless role.in?(%w[member moderator])

    membership.update!(role: role)
    redirect_to crew, status: :see_other, notice: "Роль участника обновлена."
  end
end
