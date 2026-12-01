class ApplicationPolicy
  def initialize(user, record)
    @user = user
    @record = record
  end

  private

  attr_reader :user, :record

  def active_user?
    user&.persisted? && user.active_for_authentication?
  end

  def owner?(owner_id)
    active_user? && user.id == owner_id
  end

  def platform_admin?
    active_user? && user.platform_admin?
  end

  def crew_member?(crew_id)
    crew_membership(crew_id).present?
  end

  def crew_captain?(crew_id)
    crew_membership(crew_id)&.captain? == true
  end

  def crew_moderator?(crew_id)
    crew_membership(crew_id)&.role.in?(%w[captain moderator])
  end

  def crew_membership(crew_id)
    user.crew_memberships.find_by(crew_id: crew_id) if crew_id && active_user?
  end

  class Scope
    def initialize(user, scope)
      @user = user
      @scope = scope
    end

    private

    attr_reader :user, :scope

    def active_user?
      user&.persisted? && user.active_for_authentication?
    end

    def member_crew_ids
      user.crew_memberships.select(:crew_id)
    end

    def moderated_crew_ids
      user.crew_memberships.where(role: %i[captain moderator]).select(:crew_id)
    end
  end
end
