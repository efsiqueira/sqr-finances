# frozen_string_literal: true

module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :require_authentication
    helper_method :authenticated?, :current_user
  end

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :require_authentication, **options
    end
  end

  private

  def authenticated?
    current_user.present?
  end

  def current_user
    Current.user ||= User.find_by(id: session[:user_id]) if session[:user_id]
  end

  def require_authentication
    redirect_to login_path, alert: I18n.t("flash.authentication.required", default: "Faça login para continuar.") unless authenticated?
  end

  def redirect_if_authenticated
    redirect_to root_path if authenticated?
  end

  def start_new_session_for(user)
    saved_locale = session[:locale] || cookies[:locale]
    reset_session
    session[:locale] = saved_locale if saved_locale.present?
    session[:user_id] = user.id
    Current.user = user
  end

  def terminate_session
    saved_locale = session[:locale] || cookies[:locale]
    reset_session
    session[:locale] = saved_locale if saved_locale.present?
    Current.user = nil
  end
end
