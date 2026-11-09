# frozen_string_literal: true

class ApplicationController < ActionController::Base
  include ActionView::RecordIdentifier
  include Authentication
  include FeatureFlagsHelper

  helper_method :feature_enabled?

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  around_action :switch_locale

  rescue_from ActiveRecord::RecordNotFound, with: :render_not_found

  protected

  def append_info_to_payload(payload)
    super
    payload[:user_id] = Current.user&.id if defined?(Current) && Current.user
    payload[:request_id] = request.request_id
    payload[:ip] = request.remote_ip
  end

  private

  def render_not_found
    head :not_found
  end

  def switch_locale(&action)
    locale = extract_locale
    if params[:locale].present? && valid_locale?(params[:locale])
      session[:locale] = params[:locale].to_s
      cookies[:locale] = { value: params[:locale].to_s, expires: 1.year.from_now }
    end

    I18n.with_locale(locale || I18n.default_locale, &action)
  end

  def extract_locale
    locale = params[:locale] || session[:locale] || cookies[:locale]
    return locale.to_sym if locale.present? && valid_locale?(locale)

    nil
  end

  def valid_locale?(locale)
    I18n.available_locales.map(&:to_s).include?(locale.to_s)
  end
  helper_method :valid_locale?
end
