# frozen_string_literal: true

module Admin
  class BaseController < ApplicationController
    before_action :require_admin!

    private

    def require_admin!
      return if Current.user&.admin?

      raise ActionController::RoutingError, "Not Found"
    end
  end
end
