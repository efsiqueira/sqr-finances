# frozen_string_literal: true

class LocalesController < ApplicationController
  allow_unauthenticated_access only: :update

  def update
    locale = params[:locale].to_s
    if valid_locale?(locale)
      session[:locale] = locale
      cookies[:locale] = { value: locale, expires: 1.year.from_now }
    end

    redirect_back fallback_location: root_path, status: :see_other
  end
end
