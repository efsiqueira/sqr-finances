# frozen_string_literal: true

module Admin
  class BaseController < ApplicationController
    before_action :require_admin!

    private

    def require_admin!
      return if Current.user&.admin?

      redirect_to root_path, alert: "Acesso não autorizado. Área restrita a administradores."
    end
  end
end
