module Moderation
  class AuditLogsController < ApplicationController
    PAGE_SIZE = 50
    before_action :require_browser_format
    before_action :authenticate_user!
    after_action :verify_authorized
    after_action :verify_policy_scoped

    def index
      authorize AuditLog, :show?
      @page = params[:page].to_s.to_i.clamp(1, 1000)
      entries = policy_scope(AuditLog).order(created_at: :desc, id: :desc)
        .offset((@page - 1) * PAGE_SIZE).limit(PAGE_SIZE + 1).to_a
      @has_next = entries.size > PAGE_SIZE && @page < 1000
      @entries = entries.first(PAGE_SIZE)
    end
  end
end
